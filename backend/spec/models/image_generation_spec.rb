# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageGeneration do
  let(:now) { Time.zone.parse("2026-12-18 12:00") }

  it "is valid with the factory defaults" do
    expect(build(:image_generation)).to be_valid
  end

  it "accepts only the known statuses, error codes and sample types" do
    expect(build(:image_generation, status: "partial")).not_to be_valid
    expect(build(:image_generation, error_code: "quota_exceeded")).not_to be_valid
    expect(build(:image_generation, sample_type: "Food", sample_id: SecureRandom.uuid)).not_to be_valid
    described_class::ERROR_CODES.each do |code|
      expect(build(:image_generation, status: "failed", error_code: code)).to be_valid
    end
  end

  it "requires the provider, model, prompt and aspect ratio, and a non-negative cost" do
    %i[provider model prompt aspect_ratio].each do |attribute|
      expect(build(:image_generation, attribute => nil)).not_to be_valid
    end
    expect(build(:image_generation, estimated_cost_usd: -1)).not_to be_valid
  end

  it "reads its sample polymorphically, nil once the sample is gone" do
    exercise = create(:exercise)
    generation = create(:image_generation, image_style: create(:image_style, :exercise), sample: exercise)

    expect(generation.reload.sample).to eq(exercise)
    exercise.destroy!
    expect(generation.reload.sample).to be_nil
  end

  it ".stale picks queued/running generations older than 30 minutes" do
    stale = create(:image_generation, status: "running", created_at: now - 31.minutes)
    create(:image_generation, status: "queued", created_at: now - 29.minutes)
    create(:image_generation, status: "succeeded", created_at: now - 2.hours)

    expect(described_class.stale(now)).to eq([ stale ])
  end

  it ".monthly_cost_usd sums this month's non-failed generations of a scope" do
    style = create(:image_style)
    organization = style.organization
    create(:image_generation, image_style: style, estimated_cost_usd: 0.035, created_at: now)
    create(:image_generation, image_style: style, status: "succeeded", estimated_cost_usd: 0.04, created_at: now)
    create(:image_generation, image_style: style, status: "failed", estimated_cost_usd: 0.5, created_at: now)
    create(:image_generation, image_style: style, estimated_cost_usd: 1, created_at: now - 1.month)
    create(:image_generation, image_style: create(:image_style, :global), estimated_cost_usd: 0.063, created_at: now)

    expect(described_class.monthly_cost_usd(organization, now: now)).to eq(BigDecimal("0.075"))
    expect(described_class.monthly_cost_usd(nil, now: now)).to eq(BigDecimal("0.063"))
  end
end
