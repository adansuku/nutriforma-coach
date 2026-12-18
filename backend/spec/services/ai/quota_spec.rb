# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Quota do
  let(:organization) { create(:organization) }

  it "sums this calendar month's input + output tokens of the organization only" do
    create(:ai_usage, organization: organization, input_tokens: 1000, output_tokens: 500)
    create(:ai_usage, organization: organization, input_tokens: 100, output_tokens: 0, created_at: 1.month.ago)
    create(:ai_usage, input_tokens: 9999, output_tokens: 9999)
    create(:ai_usage, organization: nil, input_tokens: 9999, output_tokens: 0)

    expect(described_class.new(organization).used).to eq(1500)
  end

  it "uses the default limit, or the organization's override" do
    expect(described_class.new(organization).limit).to eq(2_000_000)

    organization.update!(ai_monthly_token_limit: 1000)
    expect(described_class.new(organization).limit).to eq(1000)
  end

  it "is exceeded once the month's usage reaches the limit" do
    organization.update!(ai_monthly_token_limit: 1500)
    quota = -> { described_class.new(organization) }
    create(:ai_usage, organization: organization, input_tokens: 1000, output_tokens: 499)

    expect(quota.call).not_to be_exceeded
    expect(quota.call.remaining).to eq(1)

    create(:ai_usage, organization: organization, input_tokens: 1, output_tokens: 0)
    expect(quota.call).to be_exceeded
    expect(quota.call.remaining).to eq(0)
  end

  it "resets with a new month" do
    organization.update!(ai_monthly_token_limit: 10)
    create(:ai_usage, organization: organization, input_tokens: 10, output_tokens: 0)

    expect(described_class.new(organization, now: 1.month.from_now)).not_to be_exceeded
  end

  it "never limits staff (no organization)" do
    quota = described_class.new(nil)

    expect(quota).to be_unlimited
    expect(quota).not_to be_exceeded
    expect(quota.limit).to be_nil
  end
end
