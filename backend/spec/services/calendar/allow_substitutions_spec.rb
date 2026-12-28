# frozen_string_literal: true

require "rails_helper"

# NUTRI-054: the coach's lock travels with every copy of a block or plan row.
RSpec.describe "allow_substitutions propagation" do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:client) { create(:user) }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:monday) { Date.new(2027, 1, 11) }
  let(:sessions) { Session.joins(:training_plan).where(training_plans: { user_id: client.id }) }
  let(:meals) { Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id }) }
  let(:session_source) { session_block(organization, allow_substitutions: false) }
  let(:day_source) do
    recipe_block(organization, "nutrition_day", [ { recipe: create(:recipe), meal_type: "lunch" } ],
                 allow_substitutions: false)
  end

  around { |example| travel_to(Time.zone.local(2027, 1, 4, 10)) { example.run } }

  def apply(block, starts_on: monday)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                             starts_on: starts_on).call
  end

  it "copies it on apply, from each leaf block" do
    week = training_week(organization, { 0 => session_source, 1 => session_block(organization) })
    apply(week)
    apply(day_source)

    expect(sessions.order(:day).pluck(:allow_substitutions)).to eq([ false, true ])
    expect(meals.pluck(:allow_substitutions)).to eq([ false ])
  end

  it "keeps it on a range copy" do
    apply(session_source)
    apply(day_source)

    Calendar::CopyRange.new(organization: organization, coach_client: link, performed_by: coach, from: monday,
                            to: monday, targets: [ monday + 7 ]).call

    expect(sessions.pluck(:allow_substitutions)).to eq([ false, false ])
    expect(meals.pluck(:allow_substitutions)).to eq([ false, false ])
  end

  it "takes the block's current value on reapply" do
    operation = apply(session_source).operation
    session_source.update!(allow_substitutions: true)

    Calendar::ReapplyOperation.new(organization: organization, coach_client: link, operation: operation,
                                   performed_by: coach).call

    expect(sessions.pluck(:allow_substitutions)).to eq([ true ])
  end

  it "is kept by duplicate and save-as-block" do
    expect(Blocks::DuplicateBlock.call(session_source, organization: organization, user: coach).allow_substitutions).to be(false)

    apply(session_source)
    apply(day_source)
    from_session = Blocks::SaveFromSession.call(organization: organization, user: coach, session: sessions.sole,
                                                attributes: { name: "Copia" })
    from_day = Blocks::SaveFromPlanDay.call(organization: organization, user: coach,
                                            plan: meals.sole.nutrition_plan, day: meals.sole.day,
                                            attributes: { name: "Día" })

    expect([ from_session, from_day ].map(&:allow_substitutions)).to eq([ false, false ])
  end

  it "copies it from a standalone meal block" do
    meal_source = recipe_block(organization, "meal", [ { recipe: create(:recipe), meal_type: "lunch" } ],
                               allow_substitutions: false)

    apply(meal_source)

    expect(meals.pluck(:allow_substitutions)).to eq([ false ])
  end

  it "takes the diet block's current value on reapply" do
    operation = apply(day_source).operation
    day_source.update!(allow_substitutions: true)

    Calendar::ReapplyOperation.new(organization: organization, coach_client: link, operation: operation,
                                   performed_by: coach).call

    expect(meals.pluck(:allow_substitutions)).to eq([ true ])
  end

  it "is kept by a scaled copy of a diet block" do
    copy = Blocks::ScaleBlock.call(day_source, organization: organization, user: coach, target_kcal: 2000)

    expect(copy.id).not_to eq(day_source.id)
    expect(copy.allow_substitutions).to be(false)
  end

  it "comes back on a meal with an undone removal" do
    apply(day_source)
    travel 1.minute
    open_day = recipe_block(organization, "nutrition_day", [ { recipe: create(:recipe), meal_type: "lunch" } ])
    apply(open_day)
    expect(meals.pluck(:allow_substitutions)).to eq([ true ])

    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call

    expect(meals.pluck(:allow_substitutions)).to eq([ false ])
  end

  it "comes back with an undone removal" do
    apply(session_source)
    travel 1.minute
    operation = apply(session_block(organization)).operation

    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call

    expect(operation.reload.undone_at).to be_present
    expect(sessions.pluck(:allow_substitutions)).to eq([ false ])
  end
end
