# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Http do
  it "uses 10 s open and 120 s read timeouts and TLS for https" do
    response = instance_double(Net::HTTPOK, code: "200", body: "{}")
    allow(response).to receive(:[]).with("content-type").and_return("application/json")
    connection = instance_double(Net::HTTP)
    allow(connection).to receive(:request) do |request|
      expect(request["Authorization"]).to eq("Key k")
      expect(request["Content-Type"]).to eq("application/json")
      expect(JSON.parse(request.body)).to eq("prompt" => "x")
      response
    end
    allow(Net::HTTP).to receive(:start)
      .with("fal.run", 443, use_ssl: true, open_timeout: 10, read_timeout: 120).and_yield(connection)

    result = described_class.new.post_json("https://fal.run/fal-ai/flux/dev", body: { prompt: "x" },
                                                                              headers: { "Authorization" => "Key k" })

    expect(result).to have_attributes(status: 200, body: "{}", content_type: "application/json")
    expect(result).to be_success
  end

  it "turns transport failures into ProviderError" do
    allow(Net::HTTP).to receive(:start).and_raise(Net::ReadTimeout)

    expect { described_class.new.get("https://v3.fal.media/x.png") }.to raise_error(Images::ProviderError, /ReadTimeout/)
    expect { described_class.new.get("not a url") }.to raise_error(Images::ProviderError)
  end
end
