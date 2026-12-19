# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: scaling a meal or nutrition day to a kcal target.
RSpec.describe Blocks::ScaleBlock do
  let(:organization) { create(:organization) }
  let(:author) { create(:user, :coach) }
  let(:user) { create(:user, :coach) }
  let(:day) do
    create(:block, :nutrition_day, :published, organization: organization, created_by: author, name: "Día tipo",
                                               tags: %w[base], version: 3)
  end

  # 4 meals, 2 400 kcal.
  before do
    [ [ "breakfast", 450, 1.0 ], [ "lunch", 720, 1.5 ], [ "snack", 230, 1.0 ], [ "dinner", 512, 1.25 ] ]
      .each_with_index do |(meal_type, kcal, servings), index|
      recipe = create(:recipe, kcal: kcal, protein: kcal / 20.0, carbs: kcal / 8.0, fat: kcal / 30.0, fiber_g: 5)
      create(:block_recipe, block: day, recipe: recipe, meal_type: meal_type, servings: servings, position: index)
    end
  end

  def kcal_of(block)
    query = Blocks::NutritionQuery.new([ block ])
    query.totals(block.id).totals
  end

  def scale(block = day, **options)
    described_class.call(block, organization: organization, user: user, target_kcal: 2000, **options)
  end

  it "creates a scaled draft copy within ±2 % of the target, leaving the original untouched" do
    before = kcal_of(day)
    copy = scale

    expect(before[:kcal]).to eq(2400)
    expect(copy).to have_attributes(status: "draft", copied_from_id: day.id, version: 1, created_by: user,
                                    name: "Día tipo · 2000 kcal", kind: "nutrition_day", tags: %w[base])
    totals = kcal_of(copy)
    expect(totals[:kcal]).to be_within(40).of(2000)
    expect(totals[:protein]).to be_within(before[:protein] * 2000 / 2400 * 0.02).of(before[:protein] * 2000 / 2400)
    expect(copy.block_recipes.map(&:meal_type)).to eq(%w[breakfast lunch snack dinner])
    expect(kcal_of(day.reload)).to eq(before)
    expect(day.version).to eq(3)
  end

  it "scales in place, keeping the rows and incrementing the version" do
    row_ids = day.block_recipes.map(&:id)

    expect { scale(in_place: true, expected_version: 3) }.not_to change(Block, :count)

    expect(day.reload.version).to eq(4)
    expect(day.block_recipes.map(&:id)).to eq(row_ids)
    expect(kcal_of(day)[:kcal]).to be_within(40).of(2000)
  end

  it "raises StaleVersion in place with an old version, and changes nothing" do
    expect { scale(in_place: true, expected_version: 2) }.to raise_error(Blocks::StaleVersion)
    expect(kcal_of(day.reload)[:kcal]).to eq(2400)
  end

  it "keeps the scaled name within 120 characters" do
    day.update!(name: "x" * 120)

    expect(scale.name).to end_with(" · 2000 kcal").and(satisfy { |name| name.length <= 120 })
  end

  it "refuses a week or a training block (not_supported)" do
    [ create(:block, :nutrition_week, organization: organization), create(:block, organization: organization) ].each do |block|
      expect { scale(block) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
        expect(e.record.errors.details[:kind]).to include(a_hash_including(error: :not_supported))
      }
    end
  end

  it "refuses a target that isn't an integer between 100 and 10000" do
    [ 99, 10_001, "abc", 2000.5, nil, "" ].each do |target|
      expect { described_class.call(day, organization: organization, user: user, target_kcal: target) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
        expect(e.record.errors.details[:base]).to include(a_hash_including(error: :target_kcal_out_of_range))
      }
    end
    expect(described_class.call(day, organization: organization, user: user, target_kcal: "2000").name).to end_with("2000 kcal")
  end

  it "refuses a block without kcal (no_kcal) and creates nothing" do
    empty = create(:block, :nutrition_day, organization: organization)

    expect { scale(empty) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
      expect(e.record.errors.details[:recipes]).to include(a_hash_including(error: :no_kcal))
    }
    expect(Block.where(copied_from_id: empty.id)).to be_empty
  end

  it "fails on the row when a scaled serving goes above 50" do
    meal = create(:block, :meal, organization: organization)
    create(:block_recipe, block: meal, recipe: create(:recipe, kcal: 100), servings: 1, meal_type: nil)

    expect { described_class.call(meal, organization: organization, user: user, target_kcal: 6000) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
      expect(e.record).to be_a(BlockRecipe)
    }
    expect(Block.where(copied_from_id: meal.id)).to be_empty
  end

  # NUTRI-114: the source may be a published global template.
  describe "with a global template" do
    def global_day(recipe, **attributes)
      create(:block, :nutrition_day, :global, **attributes).tap do |block|
        create(:block_recipe, block: block, recipe: recipe, servings: 1)
      end
    end

    it "copies it into the organization, its target in proportion" do
      template = global_day(create(:recipe, kcal: 1000), name: "Día tipo", target: { "kcal" => 1000, "protein" => 100 })

      expect(scale(template)).to have_attributes(organization: organization, catalog_key: nil, status: "draft",
                                                 copied_from_id: template.id, name: "Día tipo · 2000 kcal",
                                                 target: { "kcal" => 2000, "protein" => 200 })
      expect(template.reload).to have_attributes(organization_id: nil, version: 1, target: { "kcal" => 1000, "protein" => 100 })
    end

    it "saves nothing when a scaled serving is not valid" do
      template = global_day(create(:recipe, kcal: 10))

      expect { scale(template) }.to raise_error(ActiveRecord::RecordInvalid).and not_change(Block, :count)
    end

    it "refuses a retired template and another organization's block" do
      foreign = create(:block, :nutrition_day, :published).tap { |block| create(:block_recipe, block: block) }

      [ global_day(create(:recipe), status: "draft"), foreign ].each do |block|
        expect { scale(block) }.to raise_error(ActiveRecord::RecordNotFound).and not_change(Block, :count)
      end
    end
  end
end
