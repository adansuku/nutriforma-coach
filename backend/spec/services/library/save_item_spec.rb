# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: creating and updating private library items.
RSpec.describe Library::SaveItem do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization).user }
  let(:oats) { create(:food, kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10) }
  let(:milk) { create(:food, :private_item, organization: organization, kcal_100g: 46, protein_100g: 3.4,
                                            carbs_100g: 4.8, fat_100g: 1.6, fiber_100g: 0) }

  def create_recipe(ingredients:, **attributes)
    described_class.create(Recipe, organization: organization, user: user,
                                   attributes: { name: "Porridge", base_servings: 2 }.merge(attributes),
                                   ingredients: ingredients)
  end

  describe ".create" do
    it "stores the item in the organization, created by the user, as a draft by default" do
      exercise = described_class.create(Exercise, organization: organization, user: user, attributes: { name: "Squat" })

      expect(exercise).to be_persisted
      expect(exercise).to have_attributes(organization: organization, created_by: user, status: "draft")
    end

    it "keeps an explicit status" do
      food = described_class.create(Food, organization: organization, user: user,
                                          attributes: { name: "Kefir", status: "published" })

      expect(food.status).to eq("published")
    end

    it "forces source 'own' on a food" do
      food = described_class.create(Food, organization: organization, user: user,
                                          attributes: { name: "Kefir", source: "usda" })

      expect(food.source).to eq("own")
    end

    it "marks a submitted image as the coach's own" do
      exercise = described_class.create(Exercise, organization: organization, user: user,
                                                  attributes: { name: "Squat", image_url: "https://img.test/a.jpg" })

      expect(exercise.image_origin).to eq("own")
    end

    it "computes a recipe's macros from its foods (global and own)" do
      recipe = create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 50, note: "fine" },
                                            { "food_id" => milk.id, "quantity_g" => 200 } ])

      # oats 190 kcal + milk 92 kcal = 282 / 2 servings
      expect(recipe.reload).to have_attributes(kcal: 141, protein: 6.7, carbs: 19.8, fat: 3.4, fiber_g: 2.5)
      expect(recipe.recipe_foods.map { |rf| [ rf.food_id, rf.quantity_g, rf.note ] })
        .to contain_exactly([ oats.id, 50.0, "fine" ], [ milk.id, 200.0, nil ])
    end

    it "computes zero macros for a recipe without foods" do
      recipe = create_recipe(ingredients: nil)

      expect(recipe.reload).to have_attributes(kcal: 0, protein: 0.0)
    end

    it "rejects another organization's food and saves nothing" do
      foreign = create(:food, :private_item)

      expect { create_recipe(ingredients: [ { food_id: foreign.id, quantity_g: 10 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid, /Los alimentos deben estar en la biblioteca/)
        .and not_change(Recipe, :count)
    end

    it "rejects a global draft food and an unknown id" do
      draft = create(:food, status: "draft")

      [ draft.id, SecureRandom.uuid, "not-a-uuid" ].each do |food_id|
        expect { create_recipe(ingredients: [ { food_id: food_id, quantity_g: 10 } ]) }
          .to raise_error(ActiveRecord::RecordInvalid)
      end
      expect(Recipe.count).to eq(0)
    end

    it "rejects a malformed ingredient list" do
      [ [ nil ], [ "x" ], [ { quantity_g: 10 } ], "oats" ].each do |ingredients|
        expect { create_recipe(ingredients: ingredients) }
          .to raise_error(ActiveRecord::RecordInvalid, /Los alimentos deben ser una lista/)
      end
    end

    it "rejects a non-positive quantity and rolls back the recipe" do
      expect { create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 0 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid, /La cantidad/)
        .and not_change(Recipe, :count)
    end
  end

  describe ".update" do
    it "replaces the ingredients when given and recomputes the macros" do
      recipe = create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 50 } ])

      described_class.update(recipe, attributes: { base_servings: 1 }, ingredients: [ { food_id: milk.id, quantity_g: 100 } ])

      expect(recipe.reload.recipe_foods.map(&:food_id)).to eq([ milk.id ])
      expect(recipe.kcal).to eq(46)
    end

    it "keeps the ingredients when none are given, recomputing for new servings" do
      recipe = create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 100 } ])

      described_class.update(recipe, attributes: { base_servings: 4 })

      expect(recipe.reload.recipe_foods.count).to eq(1)
      expect(recipe.kcal).to eq(95)
    end

    it "clears the ingredients with an empty list" do
      recipe = create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 100 } ])

      described_class.update(recipe, attributes: {}, ingredients: [])

      expect(recipe.reload.recipe_foods).to be_empty
      expect(recipe.kcal).to eq(0)
    end

    it "keeps the old ingredients when the new list is invalid" do
      recipe = create_recipe(ingredients: [ { food_id: oats.id, quantity_g: 100 } ])

      expect { described_class.update(recipe, attributes: { name: "New" }, ingredients: [ { food_id: SecureRandom.uuid } ]) }
        .to raise_error(ActiveRecord::RecordInvalid)
      expect(recipe.reload).to have_attributes(name: "Porridge", kcal: 190)
      expect(recipe.recipe_foods.count).to eq(1)
    end

    it "recomputes the private recipes using a food whose macros changed" do
      recipe = create_recipe(ingredients: [ { food_id: milk.id, quantity_g: 200 } ])

      described_class.update(milk, attributes: { kcal_100g: 60 })

      expect(recipe.reload.kcal).to eq(60)
    end

    it "keeps an existing image's origin when the image isn't resubmitted" do
      exercise = create(:exercise, :private_item, organization: organization, image_url: "https://img.test/a.jpg",
                                                  image_origin: "stock")

      described_class.update(exercise, attributes: { name: "Renamed" })

      expect(exercise.reload.image_origin).to eq("stock")
    end
  end
end
