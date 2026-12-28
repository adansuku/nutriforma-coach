# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Provider do
  let(:keys) { { "FAL_KEY" => "fal-secret", "OPENAI_API_KEY" => "sk-secret" } }

  context "in test" do
    it "always falls back to the fake provider, even with a key" do
      choice = described_class.choice("fal", env: keys)

      expect(choice).to have_attributes(requested: "fal", used: "fake", reason: :test_env, key_env: "FAL_KEY")
      expect(choice).to be_fallback
      expect(described_class.build("fal", env: keys)).to be_a(Images::FakeProvider)
      expect(described_class.build("openai", env: keys)).to be_a(Images::FakeProvider)
    end
  end

  context "outside test" do
    before { allow(Rails.env).to receive(:test?).and_return(false) }

    it "builds the real provider when its key is set" do
      expect(described_class.choice("fal", env: keys)).to have_attributes(used: "fal", reason: nil)
      expect(described_class.build("fal", env: keys)).to be_a(Images::FalProvider)
      expect(described_class.build("openai", env: keys)).to be_a(Images::OpenaiProvider)
    end

    it "falls back to the fake provider when the key is missing, and says which" do
      choice = described_class.choice("fal", env: { "FAL_KEY" => " " })

      expect(choice).to have_attributes(used: "fake", reason: :missing_key, key_env: "FAL_KEY")
      expect(choice.fallback_message).to eq("Proveedor de prueba: falta FAL_KEY")
      expect(described_class.build("openai", env: {})).to be_a(Images::FakeProvider)
    end

    it "uses the fake provider when the style asks for it, without a fallback reason" do
      choice = described_class.choice("fake", env: keys)

      expect(choice).to have_attributes(used: "fake", reason: nil)
      expect(choice).not_to be_fallback
      expect(choice.fallback_message).to be_nil
    end

    it "estimates the cost of what actually runs" do
      expect(described_class.choice("fal", env: keys).cost_usd("fal-ai/flux/dev")).to eq(BigDecimal("0.025"))
      expect(described_class.choice("fal", env: {}).cost_usd("fal-ai/flux/dev")).to eq(0)
      expect(described_class.choice("fal", env: {}).model_for("fal-ai/flux/dev")).to eq("fake-v1")
    end
  end
end
