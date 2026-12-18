# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::RunPreview do
  let(:style) { create(:image_style, style_url: "https://cdn.example.com/lora.safetensors") }
  let(:generation) { create(:image_generation, image_style: style, seed: 5, negative_prompt: "text") }

  it "runs the fake provider and attaches the PNG → succeeded" do
    described_class.call(generation)

    generation.reload
    expect(generation).to have_attributes(status: "succeeded", error_code: nil, seed: 5)
    expect(generation.started_at).to be_present
    expect(generation.finished_at).to be_present
    expect(generation.image).to be_attached
    expect(generation.image.content_type).to eq("image/png")
    expect(generation.image.download[0, 8]).to eq("\x89PNG\r\n\x1A\n".b)
  end

  it "sends the stored request plus the style URL, and keeps the provider's seed" do
    provider = instance_double(Images::FalProvider)
    allow(provider).to receive(:generate) do |request|
      expect(request).to have_attributes(prompt: generation.prompt, negative_prompt: "text", model: "fake-v1",
                                         aspect_ratio: "16:9", seed: 5,
                                         style_url: "https://cdn.example.com/lora.safetensors")
      Images::Result.new(bytes: "\xFF\xD8\xFFjpeg".b, content_type: "image/jpeg", seed: 77)
    end

    described_class.call(generation, provider: provider)

    expect(generation.reload).to have_attributes(status: "succeeded", seed: 77)
    expect(generation.image.filename.to_s).to eq("preview-#{generation.id}.jpg")
  end

  it "fails with provider_error when the provider raises" do
    provider = instance_double(Images::FalProvider)
    allow(provider).to receive(:generate).and_raise(Images::ProviderError, "status 500")

    described_class.call(generation, provider: provider)

    expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error")
    expect(generation.image).not_to be_attached
    expect(generation.finished_at).to be_present
  end

  it "fails with provider_error on anything unexpected, without raising" do
    provider = instance_double(Images::FalProvider)
    allow(provider).to receive(:generate).and_raise(NoMethodError)

    expect { described_class.call(generation, provider: provider) }.not_to raise_error
    expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error")
  end

  it "fails with provider_error when a real provider lost its key since it was queued" do
    generation.update!(provider: "fal", model: "fal-ai/flux-lora")

    described_class.call(generation)

    expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error")
  end

  it "fails with sample_missing when the sample was deleted" do
    generation.sample.destroy!

    described_class.call(generation.reload)

    expect(generation.reload).to have_attributes(status: "failed", error_code: "sample_missing")
  end

  it "calls the provider once when the same generation is run twice (a duplicated job)" do
    provider = instance_double(Images::FalProvider)
    allow(provider).to receive(:generate)
      .and_return(Images::Result.new(bytes: png_bytes, content_type: "image/png", seed: nil))
    stale_copy = ImageGeneration.find(generation.id)

    described_class.call(generation, provider: provider)
    described_class.call(stale_copy, provider: provider)

    expect(provider).to have_received(:generate).once
    expect(generation.reload).to have_attributes(status: "succeeded", error_code: nil)
    expect(ActiveStorage::Attachment.where(record: generation, name: "image").count).to eq(1)
  end

  it "still fails the generation, without raising, when saving the outcome breaks" do
    allow(generation).to receive(:update!).and_raise(ActiveRecord::StatementInvalid, "connection lost")

    expect { described_class.call(generation) }.not_to raise_error
    expect(ImageGeneration.find(generation.id))
      .to have_attributes(status: "failed", error_code: "provider_error", finished_at: be_present)
  end

  it "leaves a generation that is no longer queued as it is" do
    generation.update!(status: "failed", error_code: "timed_out")

    described_class.call(generation)

    expect(generation.reload).to have_attributes(status: "failed", error_code: "timed_out")
    expect(generation.image).not_to be_attached
  end
end
