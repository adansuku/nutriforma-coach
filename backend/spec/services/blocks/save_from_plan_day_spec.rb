# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: saving a day of a client's nutrition plan as a nutrition_day block.
RSpec.describe Blocks::SaveFromPlanDay do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization, role: "coach").user }
  let(:client) { create(:profile, sport: "trail", meal_times: { "lunch" => "13:30" }).user }
  let(:plan) { create(:nutrition_plan, user: client) }
  let(:oats) { create(:recipe, name: "Avena") }
  let(:rice) { create(:recipe, name: "Arroz") }
  let(:soup) { create(:recipe, name: "Sopa") }

  def save(day: 2, **attributes)
    described_class.call(organization: organization, user: user, plan: plan, day: day,
                         attributes: { name: "Día de carga" }.merge(attributes))
  end

  before do
    create(:meal, nutrition_plan: plan, day: 2, type: "dinner", recipe: soup, servings: nil)
    create(:meal, nutrition_plan: plan, day: 2, type: "breakfast", recipe: oats, servings: 1.5)
    create(:meal, nutrition_plan: plan, day: 2, type: "lunch", recipe: rice, servings: 2)
    create(:meal, nutrition_plan: plan, day: 3, type: "lunch", recipe: oats)
  end

  it "creates a plan-sourced nutrition_day with one row per meal of the day, in meal-time order" do
    block = save(tags: %w[carga], description: "Antes de la carrera")

    expect(block).to be_persisted.and have_attributes(kind: "nutrition_day", source: "plan", status: "draft",
                                                      name: "Día de carga", sport: "trail", tags: %w[carga],
                                                      created_by: user, organization: organization)
    expect(block.block_recipes.map { |row| [ row.recipe_id, row.servings, row.meal_type, row.time ] }).to eq([
      [ oats.id, 1.5, "breakfast", "08:00" ], [ rice.id, 2.0, "lunch", "13:30" ], [ soup.id, 1.0, "dinner", "21:00" ]
    ])
  end

  it "takes the sport from the attributes when given and accepts a string day" do
    expect(save(day: "2", sport: "road")).to have_attributes(sport: "road")
  end

  it "uses the default meal times when the client has no profile" do
    plan.user.profile.destroy!
    plan.reload

    expect(save.block_recipes.map(&:time)).to eq(%w[08:00 14:00 21:00])
  end

  it "refuses a day without meals and a day outside 1..7" do
    expect { save(day: 5) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
      expect(e.record.errors.details[:recipes]).to include(error: :empty_plan_day)
    }
    [ 0, 8, "x", nil ].each do |day|
      expect { save(day: day) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
        expect(e.record.errors.details[:base]).to include(error: :plan_day_outside_week)
      }
    end
    expect(Block.count).to eq(0)
  end

  it "refuses a day whose recipe is no longer in the organization's library" do
    rice.update!(status: "draft")

    expect { save }.to raise_error(ActiveRecord::RecordInvalid) { |e|
      expect(e.record.errors.details[:recipes]).to include(error: :outside_library)
    }
  end
end
