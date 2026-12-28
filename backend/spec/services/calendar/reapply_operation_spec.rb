# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: reapplying an apply with the block's current content.
RSpec.describe Calendar::ReapplyOperation do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }
  let(:strength) { session_block(organization, name: "Fuerza") }
  let(:week) { training_week(organization, { 0 => strength, 3 => strength }) }

  def apply(block, **options)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                             starts_on: monday, **options).call.operation
  end

  def reapply(operation)
    described_class.new(organization: organization, coach_client: link, operation: operation, performed_by: coach).call
  end

  def undo
    Calendar::UndoOperation.new(organization: organization, coach_client: link).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  def client_sessions
    Session.joins(:training_plan).where(training_plans: { user_id: client.id })
  end

  it "picks up the block's edits on the same dates and options" do
    original = apply(week, until_on: monday + 13)
    strength.update!(name: "Fuerza v2")
    strength.block_exercises.first.update!(sets: 10)

    result = reapply(original)

    expect(dated_sessions(client)).to eq([ monday, monday + 3, monday + 7, monday + 10 ].map { |d| [ d, "Fuerza v2" ] })
    expect(client_sessions.map { |s| s.session_exercises.first.sets }.uniq).to eq([ 10 ])
    expect(result.operation).to have_attributes(kind: "reapply", reapplied_from_id: original.id, block_id: week.id)
    expect(result.operation.payload["options"]).to eq(original.payload["options"])
    expect(result.report[:counts]).to include(sessions: 4, sessions_removed: 4, plans_created: 0)
  end

  # NUTRI-114
  it "reapplies a global template with its current content until it is retired" do
    template = global_session(name: "Plantilla")
    original = apply(template)
    template.update!(name: "Plantilla v2")

    latest = reapply(original).operation
    expect(dated_sessions(client)).to eq([ [ monday, "Plantilla v2" ] ])

    template.update!(status: "draft")
    expect { reapply(latest.reload) }.to error_code("not_reapplicable")
  end

  it "adds sessions the block gained and leaves rows of other operations alone" do
    original = apply(week)
    other = apply(session_block(organization, name: "Extra"), starts_on: monday + 3, mode: "append")
    create(:block_slot, parent_block: week, child_block: session_block(organization, name: "Nueva"), day_offset: 5)

    reapply(original)

    expect(dated_sessions(client))
      .to eq([ [ monday, "Fuerza" ], [ monday + 3, "Extra" ], [ monday + 3, "Fuerza" ], [ monday + 5, "Nueva" ] ])
    expect(client_sessions.where(calendar_operation_id: other.id).count).to eq(1)
  end

  it "keeps completed rows of the original and skips their dates" do
    original = apply(week)
    done = client_sessions.order(:day).first
    create(:completion, user: client, kind: "session", entity_id: done.id, plan_id: done.training_plan_id)
    strength.update!(name: "Fuerza v2")

    result = reapply(original)

    expect(dated_sessions(client)).to eq([ [ monday, "Fuerza" ], [ monday + 3, "Fuerza v2" ] ])
    expect(result.report[:kept]).to eq([ { type: "session", id: done.id, date: monday } ])
  end

  it "is undoable: undo restores the rows of the original apply" do
    original = apply(week)
    before = plan_rows(client)
    strength.update!(name: "Fuerza v2")
    reapply(original)

    expect(undo.operation.kind).to eq("reapply")
    expect(plan_rows(client)).to eq(before)
    expect(undo.operation).to eq(original)
    expect(client_sessions).to be_empty
  end

  it "can reapply a reapply" do
    first = reapply(apply(week)).operation
    strength.update!(name: "Fuerza v3")

    reapply(first)

    expect(dated_sessions(client).map(&:last).uniq).to eq([ "Fuerza v3" ])
  end

  it "reapplies nutrition blocks with their meal type option" do
    recipe = create(:recipe)
    meal = recipe_block(organization, "meal", [ { recipe: recipe } ])
    original = apply(meal, meal_type: "dinner")
    other = create(:recipe)
    meal.block_recipes.first.update!(recipe: other)

    reapply(original)

    expect(Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id }).pluck(:type, :recipe_id))
      .to eq([ [ "dinner", other.id ] ])
  end

  it "refuses an undone operation, a copy, or one whose block is gone" do
    undone = apply(week)
    undo

    expect { reapply(undone) }.to error_code("not_reapplicable")
    copy = CalendarOperation.create!(organization: organization, client: client, kind: "copy")
    expect { reapply(copy) }.to error_code("not_reapplicable")
    orphan = CalendarOperation.create!(organization: organization, client: client, kind: "apply",
                                       payload: { "options" => { "starts_on" => "2027-01-04" } })
    expect { reapply(orphan) }.to error_code("not_reapplicable")
  end

  it "refuses when the block now holds an allergen the client declared" do
    create(:profile, user: client, allergies: %w[huevo])
    recipe = create(:recipe)
    day = recipe_block(organization, "nutrition_day", [ { recipe: recipe, meal_type: "lunch" } ])
    original = apply(day)
    create(:recipe_food, recipe: recipe, food: create(:food, allergens: %w[huevo]))

    expect { reapply(original) }.to error_code("allergen_conflict")
  end

  it "treats an operation of another client or organization as not found" do
    foreign = CalendarOperation.create!(organization: organization, client: create(:user), kind: "apply")

    expect { reapply(foreign) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
