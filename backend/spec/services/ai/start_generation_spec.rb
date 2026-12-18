# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::StartGeneration do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:params) { { kind: "recipe", count: 3, diet: %w[gluten_free], goal: "recuperación" } }

  it "creates a queued generation with the default model and enqueues the job" do
    result = nil
    expect { result = described_class.call(organization: organization, user: coach, brief_params: params) }
      .to have_enqueued_job(AiGenerationJob)

    expect(result).to be_success
    expect(result.generation).to have_attributes(organization: organization, user: coach, kind: "recipe", count: 3,
                                                 status: "queued", model: "claude-haiku-5-5")
    expect(result.generation.brief).to include("diet" => %w[gluten_free], "goal" => "recuperación")
  end

  it "returns the brief errors and creates nothing when the brief is invalid" do
    result = described_class.call(organization: organization, user: coach, brief_params: { kind: "recipe", count: 20 })

    expect(result).not_to be_success
    expect(result.error).to eq(:invalid_brief)
    expect(result.brief.errors).to include(:count)
    expect(AiGeneration.count).to eq(0)
  end

  it "refuses when the monthly quota is used up, with an i18n message" do
    organization.update!(ai_monthly_token_limit: 100)
    create(:ai_usage, organization: organization, input_tokens: 100, output_tokens: 0)

    result = described_class.call(organization: organization, user: coach, brief_params: params)

    expect(result.error).to eq(:quota_exceeded)
    expect(result.brief.errors.full_messages).to include(a_string_including("límite mensual de IA"))
    expect(AiGeneration.count).to eq(0)
    expect(AiGenerationJob).not_to have_been_enqueued
  end

  it "records the staff admin, unwrapping a support actor" do
    admin = create(:admin)
    actor = SupportActor.new(admin: admin, organization: organization)

    generation = described_class.call(organization: organization, user: actor, brief_params: params).generation

    expect(generation).to have_attributes(user: nil, admin: admin, organization: organization)
  end

  # Test-engineer audit (NUTRI-055): support mode spends the organization's quota.
  it "applies the organization's quota to staff in support mode" do
    organization.update!(ai_monthly_token_limit: 100)
    create(:ai_usage, organization: organization, input_tokens: 60, output_tokens: 40)
    actor = SupportActor.new(admin: create(:admin), organization: organization)

    result = described_class.call(organization: organization, user: actor, brief_params: params)

    expect(result.error).to eq(:quota_exceeded)
    expect(AiGeneration.count).to eq(0)
  end

  it "lets staff generate global content without a quota" do
    admin = create(:admin)

    generation = described_class.call(organization: nil, admin: admin, brief_params: params).generation

    expect(generation).to have_attributes(organization: nil, admin: admin, status: "queued")
  end
end
