# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: moving one session or meal to another date.
RSpec.describe Calendar::MoveItem do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }
  let!(:plan) { create(:training_plan, user: client, starts_on: monday, week: 1) }
  let!(:session) { create(:session, training_plan: plan, day: 1, name: "Lunes") }

  def move(item = session, to_date:, type: item.is_a?(Session) ? "session" : "meal", **options)
    described_class.new(organization: organization, coach_client: link, performed_by: coach, type: type,
                        id: item.id, to_date: to_date, **options).call
  end

  def undo
    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  it "moves a session within its plan, after the date's items" do
    create(:session, training_plan: plan, day: 3, name: "Miércoles", position: 0)

    result = move(to_date: monday + 2)

    expect(session.reload).to have_attributes(training_plan_id: plan.id, day: 3, position: 1)
    expect(result.operation).to have_attributes(kind: "move", starts_on: monday + 2)
    expect(result.report[:moved]).to include(type: "session", from_date: monday, to_date: monday + 2, position: 1)
    expect(result.operation.payload["moved"])
      .to eq([ { "type" => "session", "id" => session.id, "from_plan_id" => plan.id, "from_day" => 1,
                 "from_position" => 0 } ])
  end

  it "moves into another week, creating its plan, and undo removes that plan" do
    before = plan_rows(client)

    result = move(to_date: monday + 9)

    new_plan = session.reload.training_plan
    expect(new_plan).to have_attributes(starts_on: monday + 7, origin: "coach", week: 2)
    expect(session.day).to eq(3)
    expect(result.report[:counts]).to eq(plans_created: 1)

    undo

    expect(plan_rows(client)).to eq(before)
    expect(TrainingPlan.exists?(new_plan.id)).to be(false)
  end

  it "inserts at a position renumbering the date's items, and undo puts them back" do
    first = create(:session, training_plan: plan, day: 2, position: 0, name: "A")
    second = create(:session, training_plan: plan, day: 2, position: 1, name: "B")
    before = plan_rows(client)

    move(to_date: monday + 1, position: 1)

    expect(dated_sessions(client).map(&:last)).to eq(%w[A Lunes B])
    expect([ first, second, session ].map { |row| row.reload.position }).to eq([ 0, 2, 1 ])

    undo

    expect(plan_rows(client)).to eq(before)
  end

  it "reorders within the same date when a new position is given" do
    create(:session, training_plan: plan, day: 1, position: 1, name: "Segunda")

    move(to_date: monday, position: 5)

    expect(dated_sessions(client).map(&:last)).to eq(%w[Segunda Lunes])
  end

  it "moves a meal" do
    meal_plan = create(:nutrition_plan, user: client, starts_on: monday)
    meal = create(:meal, nutrition_plan: meal_plan, day: 1, type: "lunch")

    move(meal, to_date: monday + 6)

    expect(meal.reload.day).to eq(7)
  end

  it "refuses a completed item, the same date and bad values" do
    expect { move(to_date: monday) }.to error_code("same_date")
    expect { move(to_date: "x") }.to error_code("invalid_dates")
    expect { move(to_date: monday + 1, position: -1) }.to error_code("invalid_position")
    expect { move(to_date: monday + 1, type: "workout") }.to error_code("invalid_item_type")

    create(:completion, user: client, kind: "session", entity_id: session.id, plan_id: plan.id)
    expect { move(to_date: monday + 1) }.to error_code("completed_item")
  end

  it "doesn't find another user's item" do
    foreign = create(:session)

    expect { move(foreign, to_date: monday + 1) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
