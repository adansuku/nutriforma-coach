# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: edge cases across apply / undo that the per-service specs don't
# pin: a block deleted after applying, a dry run that would create plans,
# undo keeping plans it didn't create and meals the client completed.
RSpec.describe "Calendar operation edge cases" do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }

  def apply(block, **options)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                             starts_on: monday, **options).call
  end

  def undo
    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call
  end

  describe "a block deleted after applying" do
    let(:block) { session_block(organization, name: "Fuerza") }
    let(:week) { training_week(organization, { 0 => block }) }
    let(:program) { training_program(organization, [ week ] * 2) }

    it "leaves the plan intact with the trace nulled, and undo still reverts it" do
      before = plan_rows(client)
      operation = apply(program).operation
      [ program, week, block ].each { |record| record.reload.destroy! }

      plans = TrainingPlan.where(user_id: client.id)
      sessions = Session.where(training_plan_id: plans.select(:id))
      expect(dated_sessions(client)).to eq([ [ monday, "Fuerza" ], [ monday + 7, "Fuerza" ] ])
      expect(sessions.flat_map(&:session_exercises).size).to eq(4)
      expect((plans.pluck(:source_block_id) + sessions.pluck(:source_block_id)).uniq).to eq([ nil ])
      expect(operation.reload.block_id).to be_nil

      undo

      expect(plan_rows(client)).to eq(before)
    end
  end

  it "dry-runs a program onto a client without plans: reports the plans it would create, writes none" do
    week = training_week(organization, { 0 => session_block(organization), 3 => session_block(organization) })
    program = training_program(organization, [ week ] * 8)

    result = nil
    expect { result = apply(program, dry_run: true) }.not_to change { [ plan_rows(client), CalendarOperation.count ] }

    expect(result.operation).to be_nil
    expect(result.report[:counts]).to include(sessions: 16, plans_created: 8)
    expect(TrainingPlan.where(user_id: client.id)).to be_empty
  end

  it "undo keeps a plan the operation wrote into but did not create, even when it ends up empty" do
    plan = create(:training_plan, user: client, starts_on: monday, week: 1)

    apply(session_block(organization))
    expect(plan.sessions.reload.size).to eq(1)

    result = undo

    expect(TrainingPlan.exists?(plan.id)).to be(true)
    expect(plan.sessions.reload).to be_empty
    expect(result.report[:deleted]).to include(sessions: 1, training_plans: 0)
  end

  it "undo keeps a created meal the client completed, and the nutrition plan that holds it" do
    apply(recipe_block(organization, "nutrition_day", [ { recipe: create(:recipe), meal_type: "lunch" },
                                                        { recipe: create(:recipe), meal_type: "dinner" } ]))
    lunch = Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id }).find_by!(type: "lunch")
    create(:completion, user: client, kind: "meal", entity_id: lunch.id, plan_id: lunch.nutrition_plan_id)

    result = undo

    expect(Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id }).pluck(:id)).to eq([ lunch.id ])
    expect(NutritionPlan.exists?(lunch.nutrition_plan_id)).to be(true)
    expect(result.report[:kept]).to eq([ { type: "meal", id: lunch.id } ])
    expect(result.report[:deleted]).to include(meals: 1, nutrition_plans: 0)
  end

  it "a move across plan windows of a coach-applied session is undone before the apply (stack order)" do
    apply(session_block(organization, name: "Fuerza"))
    session = Session.joins(:training_plan).find_by!(training_plans: { user_id: client.id })
    Calendar::MoveItem.new(organization: organization, coach_client: link, performed_by: coach, type: "session",
                           id: session.id, to_date: monday + 9).call
    expect(TrainingPlan.where(user_id: client.id).count).to eq(2)

    expect(undo.operation.kind).to eq("move")
    expect(dated_sessions(client)).to eq([ [ monday, "Fuerza" ] ])
    expect(TrainingPlan.where(user_id: client.id).count).to eq(1)

    expect(undo.operation.kind).to eq("apply")
    expect(TrainingPlan.where(user_id: client.id)).to be_empty
  end
end
