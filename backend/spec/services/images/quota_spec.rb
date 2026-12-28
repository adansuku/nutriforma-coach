# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Quota do
  let(:organization) { create(:organization) }
  let(:style) { create(:image_style, organization: organization) }

  def spend(amount, status: "succeeded", organization: self.organization, **attributes)
    create(:image_generation, image_style: style, organization: organization, estimated_cost_usd: amount,
                              status: status, **attributes)
  end

  it "uses the default budget, and the organization's own when set" do
    quota = described_class.new(organization)
    expect(quota.limit).to eq(Images::Config.monthly_budget_usd)
    expect(Images::Config.monthly_budget_usd).to eq(BigDecimal("5"))

    organization.update!(image_monthly_budget_usd: "1.5")
    expect(described_class.new(organization).limit).to eq(BigDecimal("1.5"))
  end

  it "adds up the month's non-failed generations of the organization only" do
    spend("0.4")
    spend("0.2", status: "queued")
    spend("0.9", status: "failed")
    spend("3", organization: create(:organization))
    spend("2", created_at: 2.months.ago)
    organization.update!(image_monthly_budget_usd: "1")

    quota = described_class.new(organization)

    expect(quota).to have_attributes(used: BigDecimal("0.6"), remaining: BigDecimal("0.4"), exceeded?: false)
  end

  it "is exceeded once the budget is spent and remaining never goes negative" do
    organization.update!(image_monthly_budget_usd: "0.5")
    spend("0.7")

    expect(described_class.new(organization)).to have_attributes(exceeded?: true, remaining: 0)
  end

  it "answers can_afford? and affordable_count by unit cost" do
    organization.update!(image_monthly_budget_usd: "0.1")
    spend("0.04")
    quota = described_class.new(organization)

    expect(quota.can_afford?(2, unit_cost: BigDecimal("0.03"))).to be(true)
    expect(quota.can_afford?(3, unit_cost: BigDecimal("0.03"))).to be(false)
    expect(quota.can_afford?(100, unit_cost: 0)).to be(true)
    expect(quota.affordable_count(BigDecimal("0.025"))).to eq(2)
    expect(quota.affordable_count(0)).to be_nil
  end

  it "is unlimited for staff (no organization)" do
    quota = described_class.new(nil)

    expect(quota).to have_attributes(unlimited?: true, limit: nil, remaining: nil, exceeded?: false)
    expect(quota.can_afford?(1_000, unit_cost: 5)).to be(true)
    expect(quota.affordable_count(1)).to be_nil
  end

  describe ".unit_cost" do
    it "is the price of what will run: free in test, the real price with a key" do
      priced = create(:image_style, organization: organization, provider: "fal", model: "fal-ai/flux/dev")

      expect(described_class.unit_cost(priced)).to eq(0)
      allow(Rails.env).to receive(:test?).and_return(false)
      expect(described_class.unit_cost(priced, env: { "FAL_KEY" => "k" })).to eq(BigDecimal("0.025"))
    end
  end
end
