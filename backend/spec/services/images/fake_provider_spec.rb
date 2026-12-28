# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::FakeProvider do
  def request(prompt: "A bowl of oats", seed: 7, aspect_ratio: "16:9")
    Images::Request.new(prompt: prompt, model: "fake-v1", aspect_ratio: aspect_ratio, seed: seed)
  end

  def dimensions(bytes)
    bytes[16, 8].unpack("NN")
  end

  it "returns a valid PNG sized from the aspect ratio" do
    result = described_class.new.generate(request)

    expect(result.content_type).to eq("image/png")
    expect(result.bytes[0, 8]).to eq("\x89PNG\r\n\x1A\n".b)
    expect(Marcel::MimeType.for(StringIO.new(result.bytes))).to eq("image/png")
    expect(dimensions(result.bytes)).to eq([ 320, 180 ])
    expect(result.seed).to eq(7)
    {
      "4:3" => [ 320, 240 ], "1:1" => [ 256, 256 ], "3:4" => [ 240, 320 ], "9:16" => [ 180, 320 ]
    }.each do |ratio, size|
      expect(dimensions(described_class.new.generate(request(aspect_ratio: ratio)).bytes)).to eq(size)
    end
  end

  it "is deterministic for the same prompt and seed, and differs otherwise" do
    first = described_class.new.generate(request).bytes

    expect(described_class.new.generate(request).bytes).to eq(first)
    expect(described_class.new.generate(request(seed: 8)).bytes).not_to eq(first)
    expect(described_class.new.generate(request(prompt: "Squats")).bytes).not_to eq(first)
  end

  it "is named fake" do
    expect(described_class.new.name).to eq("fake")
  end
end
