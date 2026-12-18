# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::FalProvider do
  let(:image_url) { "https://v3.fal.media/files/abc/image.jpeg" }
  let(:answer) do
    FakeImageHttp.response(200, { "images" => [ { "url" => image_url, "content_type" => "image/jpeg" } ], "seed" => 99 })
  end
  let(:jpeg) { FakeImageHttp.response(200, "\xFF\xD8\xFFjpeg-bytes".b, content_type: "image/jpeg") }

  def request(**overrides)
    Images::Request.new(prompt: "Oats bowl", negative_prompt: "text", model: "fal-ai/flux-lora", aspect_ratio: "16:9",
                        seed: 7, style_url: "https://cdn.example.com/brand.safetensors", **overrides)
  end

  def provider(http)
    described_class.new(api_key: "fal-secret", http: http)
  end

  it "posts the prompt to fal.run/<model> with the key, then downloads the https image" do
    http = FakeImageHttp.new(answer, jpeg)

    result = provider(http).generate(request)

    post, get = http.calls
    expect(post).to have_attributes(method: :post, url: "https://fal.run/fal-ai/flux-lora",
                                    headers: { "Authorization" => "Key fal-secret" })
    expect(post.body).to eq(prompt: "Oats bowl", negative_prompt: "text", image_size: "landscape_16_9", seed: 7,
                            num_images: 1, loras: [ { path: "https://cdn.example.com/brand.safetensors", scale: 1 } ])
    expect(get).to have_attributes(method: :get, url: image_url)
    expect(result).to have_attributes(bytes: "\xFF\xD8\xFFjpeg-bytes".b, content_type: "image/jpeg", seed: 99)
  end

  it "maps every aspect ratio to a fal image size" do
    {
      "16:9" => "landscape_16_9", "4:3" => "landscape_4_3", "1:1" => "square_hd",
      "3:4" => "portrait_4_3", "9:16" => "portrait_16_9"
    }.each do |ratio, size|
      http = FakeImageHttp.new(answer, jpeg)
      provider(http).generate(request(aspect_ratio: ratio))
      expect(http.calls.first.body[:image_size]).to eq(size)
    end
  end

  it "sends the LoRA only to flux-lora, and leaves out a blank negative prompt and a nil seed" do
    http = FakeImageHttp.new(answer, jpeg)

    provider(http).generate(request(model: "fal-ai/flux/dev", negative_prompt: "", seed: nil))

    expect(http.calls.first.url).to eq("https://fal.run/fal-ai/flux/dev")
    expect(http.calls.first.body.keys).to contain_exactly(:prompt, :image_size, :num_images)
  end

  it "sends no LoRA when flux-lora has no style URL" do
    http = FakeImageHttp.new(answer, jpeg)

    provider(http).generate(request(style_url: nil))

    expect(http.calls.first.body).not_to have_key(:loras)
  end

  it "keeps the request seed when fal does not echo one" do
    http = FakeImageHttp.new(FakeImageHttp.response(200, { "images" => [ { "url" => image_url } ] }),
                             FakeImageHttp.response(200, "png".b))

    result = provider(http).generate(request)

    expect(result).to have_attributes(seed: 7, content_type: "image/jpeg")
  end

  [ 401, 422, 500 ].each do |status|
    it "raises ProviderError on a #{status} answer" do
      http = FakeImageHttp.new(FakeImageHttp.response(status, { "detail" => "nope" }))

      expect { provider(http).generate(request) }.to raise_error(Images::ProviderError)
    end
  end

  it "raises ProviderError when the answer is not JSON or has no image" do
    expect { provider(FakeImageHttp.new(FakeImageHttp.response(200, "<html>"))).generate(request) }
      .to raise_error(Images::ProviderError)
    expect { provider(FakeImageHttp.new(FakeImageHttp.response(200, { "images" => [] }))).generate(request) }
      .to raise_error(Images::ProviderError)
  end

  it "never downloads a non-https image URL" do
    http = FakeImageHttp.new(FakeImageHttp.response(200, { "images" => [ { "url" => "http://evil.example/x.png" } ] }))

    expect { provider(http).generate(request) }.to raise_error(Images::ProviderError, /https/)
    expect(http.calls.size).to eq(1)
  end

  it "raises ProviderError when the download fails or is empty" do
    expect { provider(FakeImageHttp.new(answer, FakeImageHttp.response(404))).generate(request) }
      .to raise_error(Images::ProviderError)
    expect { provider(FakeImageHttp.new(answer, FakeImageHttp.response(200, ""))).generate(request) }
      .to raise_error(Images::ProviderError)
  end

  it "lets a transport error through as ProviderError" do
    http = FakeImageHttp.new(Images::ProviderError.new("Net::ReadTimeout"))

    expect { provider(http).generate(request) }.to raise_error(Images::ProviderError, "Net::ReadTimeout")
  end
end
