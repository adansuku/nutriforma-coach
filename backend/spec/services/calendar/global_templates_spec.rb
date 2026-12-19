# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: a published global template applied straight to a client, without
# a copy in the organization: the same checks and the same undo as an own block.
RSpec.describe Calendar::ApplyBlock, "with a global template" do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }
  let(:operator) { { organization: organization, coach_client: link, performed_by: coach } }
  let(:paella) do
    create(:recipe, name: "Paella").tap do |recipe|
      create(:recipe_food, recipe: recipe, food: create(:food, allergens: %w[marisco]))
    end
  end
  let(:day) do
    create(:block, :nutrition_day, :global).tap do |block|
      create(:block_recipe, block: block, recipe: create(:recipe, name: "Avena"), meal_type: "breakfast")
      create(:block_recipe, block: block, recipe: paella, meal_type: "lunch", position: 1)
    end
  end
  let(:diet_week) { global_composite("nutrition_week", { 0 => day, 2 => day }) }

  def apply(block, **options)
    described_class.new(**operator, block: block, starts_on: monday, **options).call
  end

  def undo
    Calendar::UndoOperation.new(**operator).call
  end

  it "refuses a day, or a week with it, that holds an allergen of the client, writing nothing" do
    create(:profile, user: client, allergies: %w[marisco])
    before = plan_rows(client)

    [ day, diet_week ].each do |block|
      expect { apply(block) }.to raise_error(Calendar::Error) { |error|
        expect(error.code).to eq("allergen_conflict")
        expect(error.details[:blocked].pluck(:recipe_id)).to eq([ paella.id ])
      }
      expect(apply(block, dry_run: true).report[:blocked].pluck(:allergens)).to eq([ %w[marisco] ])
    end
    expect(plan_rows(client)).to eq(before)
    expect(CalendarOperation.count).to eq(0)
  end

  it "never shows the athlete the description written for the coach, applied straight or from a copy" do
    session = global_session(name: "Técnica", description: "Reduce las repeticiones si la clase es en grupo.")
    week = global_composite("training_week", { 0 => session }, description: "Repítela cuatro semanas.")
    copy = Blocks::DuplicateBlock.call(week, organization: organization, user: coach)

    apply(week)
    apply(copy, mode: "append")

    expect(Session.where(name: "Técnica").pluck(:notes)).to eq([ nil, nil ])
    expect(copy.description).to eq("Repítela cuatro semanas.")
  end

  it "refuses the copy of that template too" do
    create(:profile, user: client, allergies: %w[marisco])
    copy = Blocks::DuplicateBlock.call(diet_week, organization: organization, user: coach)

    expect { apply(copy) }.to raise_error(Calendar::Error) { |error| expect(error.code).to eq("allergen_conflict") }
    expect(Meal.count).to eq(0)
  end

  it "undoes to the rows it replaced, even when the template was retired meanwhile" do
    session = global_session(name: "Plantilla")
    week = global_composite("training_week", { 0 => session, 2 => session })
    create(:session, training_plan: create(:training_plan, user: client, starts_on: monday), day: 1, name: "Anterior")
    create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: monday), day: 1, type: "dinner")
    before = plan_rows(client)

    apply(week)
    apply(diet_week)
    expect(dated_sessions(client)).to eq([ [ monday, "Plantilla" ], [ monday + 2, "Plantilla" ] ])
    expect(plan_rows(client)[:meals].size).to eq(4)
    [ session, week, day, diet_week ].each { |block| block.update!(status: "draft") }
    2.times { undo }

    expect(plan_rows(client)).to eq(before)
    expect(Block.where.not(organization_id: nil)).to be_empty
  end
end
