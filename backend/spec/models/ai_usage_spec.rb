# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiUsage, type: :model do
  it { is_expected.to validate_presence_of(:model) }

  it "sums the tokens of a month" do
    create(:ai_usage, input_tokens: 10, output_tokens: 5)
    create(:ai_usage, input_tokens: 1, output_tokens: 1, created_at: 2.months.ago)

    expect(described_class.in_month(Time.current).total_tokens).to eq(15)
  end
end
