# frozen_string_literal: true

require "rails_helper"

RSpec.describe LegalHelper, type: :helper do
  def with_env(value)
    previous = ENV["PRIVACY_POLICY_URL"]
    ENV["PRIVACY_POLICY_URL"] = value
    yield
  ensure
    ENV["PRIVACY_POLICY_URL"] = previous
  end

  it "uses the configured privacy policy" do
    with_env("https://example.test/legal") { expect(helper.privacy_policy_url).to eq("https://example.test/legal") }
  end

  it "falls back to the default when unset or blank" do
    [ nil, "" ].each do |value|
      with_env(value) { expect(helper.privacy_policy_url).to eq(LegalHelper::DEFAULT_PRIVACY_POLICY_URL) }
    end
  end
end
