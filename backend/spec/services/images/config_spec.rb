# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Config do
  it "lists the providers with fal first (the default)" do
    expect(described_class.providers).to eq(%w[fal openai fake])
    expect(described_class.default_provider).to eq("fal")
    expect(described_class.provider?(:openai)).to be(true)
    expect(described_class.provider?("midjourney")).to be(false)
  end

  it "lists the models and default model of each provider" do
    expect(described_class.models_for(:fal)).to eq(%w[fal-ai/flux-lora fal-ai/flux/dev fal-ai/flux-pro/v1.1])
    expect(described_class.models_for("openai")).to eq(%w[gpt-image-1])
    expect(described_class.models_for("fake")).to eq(%w[fake-v1])
    expect(described_class.models_for("unknown")).to eq([])
    expect(described_class.default_model("fal")).to eq("fal-ai/flux-lora")
    expect(described_class.default_model("openai")).to eq("gpt-image-1")
    expect(described_class.default_model("fake")).to eq("fake-v1")
  end

  it "prices each model in USD per image (provisional table)" do
    expect(described_class.price_for("fal", "fal-ai/flux-lora")).to eq(BigDecimal("0.035"))
    expect(described_class.price_for("fal", "fal-ai/flux/dev")).to eq(BigDecimal("0.025"))
    expect(described_class.price_for("fal", "fal-ai/flux-pro/v1.1")).to eq(BigDecimal("0.04"))
    expect(described_class.price_for("openai", "gpt-image-1")).to eq(BigDecimal("0.063"))
    expect(described_class.price_for("fake", "fake-v1")).to eq(0)
    expect(described_class.price_for("fal", "gpt-image-1")).to be_nil
  end

  it "names the env variable of each provider's key and whether it honours seeds" do
    expect(described_class.key_env("fal")).to eq("FAL_KEY")
    expect(described_class.key_env(:openai)).to eq("OPENAI_API_KEY")
    expect(described_class.key_env("fake")).to be_nil
    expect(described_class.supports_seed?("fal")).to be(true)
    expect(described_class.supports_seed?("openai")).to be(false)
  end

  it "lists a default model among each provider's models" do
    described_class.providers.each do |provider|
      expect(described_class.models_for(provider)).to include(described_class.default_model(provider))
    end
  end

  it "has a default monthly image budget in USD (NUTRI-058)" do
    expect(described_class.monthly_budget_usd).to eq(BigDecimal("5"))
  end
end
