# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Client do
  it "uses the fake client without a key" do
    expect(described_class.build(env: {})).to be_a(Ai::FakeClient)
  end

  it "never uses the real API in test, even with a key" do
    expect(described_class.build(env: { "ANTHROPIC_API_KEY" => "sk-test" })).to be_a(Ai::FakeClient)
  end

  it "uses the Anthropic client with a key outside test" do
    allow(Rails.env).to receive(:test?).and_return(false)

    expect(described_class.build(env: { "ANTHROPIC_API_KEY" => "sk-test" })).to be_a(Ai::AnthropicClient)
  end
end
