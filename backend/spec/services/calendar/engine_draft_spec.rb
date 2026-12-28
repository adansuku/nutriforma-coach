# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: one engine week written into a client's calendar as an
# undoable operation (the generators only build the draft).
RSpec.describe Calendar::EngineDraft do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:thursday) { Date.new(2027, 1, 7) }

  before { seed_catalog! }

  def draft(**options)
    described_class.new(organization: organization, coach_client: link, performed_by: coach, starts_on: thursday,
                        **options).call
  end

  def undo
    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  context "with a profile the engine supports" do
    let!(:profile) { create(:profile, user: client, sport: "trail", days_per_week: 4, equipment: "gym") }

    it "writes one engine week from starts_on, with origin engine, as an operation" do
      result = draft

      sessions = Session.where(calendar_operation_id: result.operation.id)
      meals = Meal.where(calendar_operation_id: result.operation.id)
      expect(sessions.count).to eq(4)
      expect(sessions.map(&:origin).uniq).to eq([ "engine" ])
      expect(sessions.flat_map(&:session_exercises)).not_to be_empty
      expect(meals.count).to eq(28)
      expect(dated_sessions(client).map(&:first)).to eq((thursday..(thursday + 3)).to_a)
      expect(result.operation).to have_attributes(kind: "engine_draft", starts_on: thursday, ends_on: thursday + 6)
      expect(TrainingPlan.where(user_id: client.id).pluck(:origin, :starts_on)).to eq([ [ "engine", thursday - 3 ] ])
      expect(NutritionPlan.where(user_id: client.id).order(:starts_on).pluck(:origin, :starts_on))
        .to eq([ [ "engine", thursday - 3 ], [ "engine", thursday + 4 ] ])
    end

    it "gives the nutrition plan it creates the draft's targets" do
      result = draft(scope: "nutrition")

      plan = NutritionPlan.find(result.operation.payload.dig("created", "nutrition_plans").first)
      expect(plan).to have_attributes(origin: "engine")
      expect(plan.target_kcal).to be_present
      expect(Session.count).to eq(0)
    end

    it "persists nothing through the generators (no plan of their own)" do
      draft(scope: "training")

      expect(Session.where(calendar_operation_id: nil).joins(:training_plan)
                    .where(training_plans: { user_id: client.id })).to be_empty
    end

    it "respects the client's injuries like the generator" do
      create(:injury, profile: profile, area: "rodilla")

      result = draft(scope: "training")

      ids = SessionExercise.joins(:session).where(sessions: { calendar_operation_id: result.operation.id }).pluck(:exercise_id)
      expect(ids & Exercise.where(muscle_group: "legs").pluck(:id)).to be_empty
    end

    it "respects the client's allergies" do
      profile.update!(allergies: %w[frutos_secos])

      result = draft(scope: "nutrition")

      recipe_ids = Meal.where(calendar_operation_id: result.operation.id).pluck(:recipe_id)
      expect(recipe_ids & Recipe.joins(:foods).where(foods: { name: %w[Almendras Nueces] }).pluck(:id)).to be_empty
    end

    it "replaces the week's items of the scope and is undone back to the previous rows" do
      plan = create(:training_plan, user: client, starts_on: thursday, week: 1)
      create(:session, training_plan: plan, day: 7, name: "Domingo")
      before = plan_rows(client)

      result = draft(scope: "training")

      expect(result.report[:conflicts].map { |entry| entry[:date] }).to eq([ thursday + 6 ])
      expect(dated_sessions(client).map(&:last)).not_to include("Domingo")

      undo

      expect(plan_rows(client)).to eq(before)
    end

    it "appends after the existing items" do
      plan = create(:training_plan, user: client, starts_on: thursday, week: 1)
      create(:session, training_plan: plan, day: 1, name: "Antes")

      draft(scope: "training", mode: "append")

      expect(dated_sessions(client).first).to eq([ thursday, "Antes" ])
      expect(dated_sessions(client).count { |date, _| date == thursday }).to eq(2)
    end

    it "writes nothing on a dry run" do
      result = draft(dry_run: true)

      expect(result.operation).to be_nil
      expect(result.report[:counts]).to include(sessions: 4, meals: 28)
      expect(plan_rows(client).values.flatten).to be_empty
    end
  end

  it "requires a profile" do
    expect { draft }.to error_code("profile_required")
  end

  it "refuses an unsupported sport for training, but drafts its nutrition" do
    create(:profile, user: client, sport: "boxing")

    expect { draft(scope: "training") }.to error_code("unsupported_sport")
    expect { draft }.to error_code("unsupported_sport")
    expect(draft(scope: "nutrition").operation).to be_present
  end

  it "validates the options" do
    create(:profile, user: client)

    expect { draft(scope: "both") }.to error_code("invalid_scope")
    expect { draft(mode: "x") }.to error_code("invalid_mode")
    expect do
      described_class.new(organization: organization, coach_client: link, performed_by: coach, starts_on: "x").call
    end.to error_code("invalid_dates")
  end
end
