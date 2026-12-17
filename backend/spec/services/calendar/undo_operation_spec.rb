# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: undoing calendar operations (a stack per client).
RSpec.describe Calendar::UndoOperation do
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
    described_class.new(organization: organization, coach_client: link, performed_by: coach).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  it "acceptance: undoing an 8-week program puts the database back to the previous rows" do
    engine = create(:training_plan, user: client, starts_on: monday - 7, week: 1)
    engine_session = create(:session, training_plan: engine, day: 7)
    create(:session_exercise, session: engine_session)
    week = training_week(organization, { 0 => session_block(organization), 3 => session_block(organization) })
    before = plan_rows(client)

    operation = apply(training_program(organization, Array.new(8) { week })).operation
    expect(TrainingPlan.where(user_id: client.id).count).to eq(9)

    result = undo

    expect(plan_rows(client)).to eq(before)
    expect(result.operation).to eq(operation)
    expect(operation.reload.undone_at).to be_present
    expect(result.report[:deleted]).to include(sessions: 16, training_plans: 8)
  end

  it "restores the rows a replace removed, with their original ids, exercises and timestamps" do
    plan = create(:training_plan, user: client, starts_on: monday)
    session = create(:session, training_plan: plan, day: 1, name: "Original", created_at: 3.days.ago)
    exercise_row = create(:session_exercise, session: session, metrics: { "rpe" => 7 })
    meal_plan = create(:nutrition_plan, user: client, starts_on: monday)
    meal = create(:meal, nutrition_plan: meal_plan, day: 1, type: "dinner", time: "21:30")
    before = plan_rows(client)

    apply(session_block(organization))
    apply(recipe_block(organization, "meal", [ { recipe: create(:recipe) } ]), meal_type: "dinner")
    expect([ Session.exists?(session.id), Meal.exists?(meal.id) ]).to eq([ false, false ])

    undo
    undo

    expect(plan_rows(client)).to eq(before)
    expect(session.session_exercises.reload.map(&:id)).to eq([ exercise_row.id ])
  end

  it "is a stack: each undo goes one operation further back" do
    first = apply(session_block(organization, name: "Uno")).operation
    second = apply(session_block(organization, name: "Dos"), mode: "append").operation

    expect(undo.operation).to eq(second)
    expect(dated_sessions(client).map(&:last)).to eq([ "Uno" ])
    expect(undo.operation).to eq(first)
    expect(dated_sessions(client)).to eq([])
    expect { undo }.to error_code("nothing_to_undo")
  end

  it "does not undo another organization's operations on the same client" do
    CalendarOperation.create!(organization: create(:organization), client: client, kind: "apply")

    expect { undo }.to error_code("nothing_to_undo")
  end

  it "keeps a created session the client completed, and the plan that holds it" do
    apply(session_block(organization, name: "Hecha"))
    session = Session.joins(:training_plan).find_by!(training_plans: { user_id: client.id })
    create(:completion, user: client, kind: "session", entity_id: session.id, plan_id: session.training_plan_id)

    result = undo

    expect(Session.exists?(session.id)).to be(true)
    expect(result.report[:kept]).to eq([ { type: "session", id: session.id } ])
    expect(result.report[:deleted]).to include(sessions: 0, training_plans: 0)
  end

  it "removes the rows of the operation even if they were edited after" do
    apply(session_block(organization, name: "Antes"))
    Session.joins(:training_plan).find_by!(training_plans: { user_id: client.id }).update!(name: "Editada")

    undo

    expect(Session.joins(:training_plan).where(training_plans: { user_id: client.id })).to be_empty
  end

  it "moves the items of a move operation back to their plan, day and position" do
    plan = create(:training_plan, user: client, starts_on: monday)
    session = create(:session, training_plan: plan, day: 5, position: 2)
    CalendarOperation.create!(organization: organization, client: client, kind: "move", payload: {
      "moved" => [ { "type" => "session", "id" => session.id, "from_plan_id" => plan.id, "from_day" => 2,
                     "from_position" => 0 } ]
    })

    result = undo

    expect(session.reload.slice(:training_plan_id, :day, :position).values).to eq([ plan.id, 2, 0 ])
    expect(result.report[:moved_back]).to eq(1)
  end

  it "reports a removed row whose plan is gone instead of failing" do
    plan = create(:training_plan, user: client, starts_on: monday)
    create(:session, training_plan: plan, day: 1)
    apply(session_block(organization))
    plan.sessions.each { |s| s.session_exercises.delete_all }
    plan.sessions.delete_all
    plan.delete

    result = undo

    expect(result.report[:not_restored].size).to eq(1)
    expect(result.report[:restored]).to eq(sessions: 0, meals: 0)
  end

  it "reports a removed meal whose recipe is gone" do
    plan = create(:nutrition_plan, user: client, starts_on: monday)
    gone = create(:meal, nutrition_plan: plan, day: 1, type: "lunch")
    apply(recipe_block(organization, "nutrition_day", [ { recipe: create(:recipe), meal_type: "lunch" } ]))
    Recipe.where(id: gone.recipe_id).delete_all

    result = undo

    expect(result.report[:not_restored]).to eq([ { "type" => "meal", "id" => gone.id } ])
    expect(Meal.exists?(gone.id)).to be(false)
  end

  it "nulls the source block of a restored row when that block is gone" do
    first_block = session_block(organization)
    apply(first_block)
    apply(session_block(organization))
    original = CalendarOperation.order(:created_at).last.payload.dig("removed", "sessions", 0, "id")
    Session.where(source_block_id: first_block.id).find_each { |s| s.update_columns(source_block_id: nil) }
    first_block.destroy!

    undo

    expect(Session.find(original).source_block_id).to be_nil
  end

  it "refuses a link that is no longer active" do
    apply(session_block(organization))
    link.update!(status: "archived", archived_at: Time.current)

    expect { undo }.to error_code("client_not_active")
  end
end
