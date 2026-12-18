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

  describe "block kinds (NUTRI-056)" do
    let(:program) { { kind: "training_program", sport: "trail", weeks: 6, count: 5 } }

    it "queues one block with the block model" do
      generation = described_class.call(organization: organization, user: coach, brief_params: program).generation

      expect(generation).to have_attributes(kind: "training_program", count: 1, model: "claude-sonnet-5-5")
      expect(generation.brief).to include("weeks" => 6, "days_per_week" => 3, "sport" => "trail")
    end

    it "refuses a block without an organization (staff)" do
      result = described_class.call(organization: nil, admin: create(:admin), brief_params: program)

      expect(result.error).to eq(:invalid_brief)
      expect(result.brief.errors.details[:kind]).to include(error: :organization_only)
      expect(AiGeneration.count).to eq(0)
    end

    context "with a client" do
      let(:athlete) { create(:user) }
      let(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: athlete) }

      before do
        profile = create(:profile, user: athlete, level: "beginner", allergies: %w[marisco])
        create(:injury, profile: profile, area: "rodilla")
      end

      it "stores the brief merged with the client's facts, never their name or email" do
        generation = described_class.call(organization: organization, user: coach,
                                          brief_params: program.merge(client_id: link.id)).generation

        expect(generation.brief).to include("client_id" => link.id, "injury_areas" => %w[rodilla], "level" => "beginner",
                                            "excluded_allergens" => %w[marisco])
        expect(generation.brief.to_s).not_to include(athlete.email)
      end

      # Test-engineer audit (NUTRI-056): privacy is checked on what is actually
      # sent to the model (system, prompt and context), not only on the brief.
      it "sends the model the client's facts but never their name or email" do
        athlete.update!(name: "Laura Gómez Privada")
        link.update!(email: athlete.email)
        create(:exercise, name: "Plancha", sport: "trail", muscle_group: "core")
        generation = described_class.call(organization: organization, user: coach,
                                          brief_params: program.merge(client_id: link.id)).generation
        client = Ai::FakeClient.new
        allow(client).to receive(:generate).and_call_original

        Ai::RunGeneration.call(generation, client: client)

        expect(client).to have_received(:generate) do |request|
          sent = [ request.system, request.prompt, request.context.to_json ].join("\n")
          expect(request.prompt).to include("Injured areas: rodilla", "Excluded allergens: marisco", "Level: beginner")
          expect(sent).not_to include(athlete.email)
          expect(sent).not_to include("Laura")
          expect(sent).not_to include("Gómez")
        end
      end

      it "refuses a client out of the actor's reach" do
        other_coach = create(:membership, organization: organization, role: "coach").user
        result = described_class.call(organization: organization, user: other_coach,
                                      brief_params: program.merge(client_id: link.id))

        expect(result.error).to eq(:invalid_brief)
        expect(result.brief.errors.full_messages).to include("Cliente no está entre tus clientes activos")
        expect(AiGeneration.count).to eq(0)
      end

      it "refuses another organization's client" do
        foreign = create(:coach_client, :active)
        result = described_class.call(organization: organization, user: coach,
                                      brief_params: program.merge(client_id: foreign.id))

        expect(result.brief.errors.details[:client_id]).to include(error: :not_found)
      end
    end
  end
end
