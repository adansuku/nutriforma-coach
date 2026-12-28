# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Config do
  it "defaults to claude-haiku-5-5, a 2M monthly quota and 16000 output tokens" do
    expect(described_class.default_model).to eq("claude-haiku-5-5")
    expect(described_class.monthly_token_limit).to eq(2_000_000)
    expect(described_class.max_tokens).to eq(16_000)
  end

  it "prices a call per million tokens" do
    expect(described_class.cost_usd("claude-haiku-5-5", input_tokens: 1_000_000, output_tokens: 1_000_000))
      .to eq(BigDecimal("0.6"))
    expect(described_class.cost_usd("claude-sonnet-5-5", input_tokens: 1200, output_tokens: 800)).to eq(BigDecimal("0.0104"))
    expect(described_class.cost_usd("claude-opus-5-5", input_tokens: 1000, output_tokens: 0)).to eq(BigDecimal("0.004"))
  end

  it "has no price for an unknown model" do
    expect(described_class.cost_usd("gpt-x", input_tokens: 1, output_tokens: 1)).to be_nil
  end

  it "uses the block model for block kinds (NUTRI-056) and the default one for items" do
    expect(described_class.model_for("training_program")).to eq("claude-sonnet-5-5")
    expect(described_class.model_for("nutrition_day")).to eq("claude-sonnet-5-5")
    expect(described_class.model_for("recipe")).to eq("claude-haiku-5-5")
    expect(described_class.price_for(described_class.block_model)).to be_present
  end
end
