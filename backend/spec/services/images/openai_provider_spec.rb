# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::OpenaiProvider do
  let(:png) { Images::Png.gradient(2, 2, top: [ 0, 0, 0 ], bottom: [ 255, 255, 255 ]) }
  let(:answer) { FakeImageHttp.response(200, { "data" => [ { "b64_json" => Base64.strict_encode64(png) } ] }) }

  def request(**overrides)
    Images::Request.new(prompt: "Oats bowl", negative_prompt: "text, watermark", model: "gpt-image-1",
                        aspect_ratio: "16:9", seed: 7, **overrides)
  end

  def provider(http)
    described_class.new(api_key: "sk-secret", http: http)
  end

  it "posts to /v1/images/generations with the bearer key and decodes the PNG" do
    http = FakeImageHttp.new(answer)

    result = provider(http).generate(request)

    call = http.calls.sole
    expect(call).to have_attributes(url: "https://api.openai.com/v1/images/generations",
                                    headers: { "Authorization" => "Bearer sk-secret" })
    expect(call.body).to eq(model: "gpt-image-1", prompt: "Oats bowl\n\nAvoid: text, watermark", size: "1536x1024",
                            quality: "medium", n: 1)
    expect(result).to have_attributes(bytes: png, content_type: "image/png", seed: nil)
  end

  it "ignores the seed and sends the prompt alone without a negative prompt" do
    http = FakeImageHttp.new(answer)

    provider(http).generate(request(negative_prompt: nil))

    expect(http.calls.sole.body).not_to have_key(:seed)
    expect(http.calls.sole.body[:prompt]).to eq("Oats bowl")
  end

  it "maps the aspect ratios to the supported sizes" do
    {
      "16:9" => "1536x1024", "4:3" => "1536x1024", "1:1" => "1024x1024", "3:4" => "1024x1536", "9:16" => "1024x1536"
    }.each do |ratio, size|
      http = FakeImageHttp.new(answer)
      provider(http).generate(request(aspect_ratio: ratio))
      expect(http.calls.sole.body[:size]).to eq(size)
    end
  end

  [ 400, 401, 429, 500 ].each do |status|
    it "raises ProviderError on a #{status} answer" do
      http = FakeImageHttp.new(FakeImageHttp.response(status, { "error" => { "message" => "nope" } }))

      expect { provider(http).generate(request) }.to raise_error(Images::ProviderError)
    end
  end

  it "raises ProviderError when the answer has no valid image" do
    [ "<html>", { "data" => [] }, { "data" => [ { "b64_json" => "%%%" } ] }, "" ].each do |body|
      http = FakeImageHttp.new(FakeImageHttp.response(200, body))

      expect { provider(http).generate(request) }.to raise_error(Images::ProviderError)
    end
  end
end
