# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: an organization's library listing and its filters.
RSpec.describe "Library queries" do
  let(:organization) { create(:organization) }
  let(:other_organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization).user }

  def names(query_class, **filters)
    query_class.new(organization: organization, user: user).call(filters).map(&:name)
  end

  describe Library::ExercisesQuery do
    let!(:global) { create(:exercise, name: "Sentadilla búlgara", sport: "strength", muscle_group: "legs") }
    let!(:own_draft) do
      create(:exercise, :draft, name: "Press banca", organization: organization, muscle_group: "chest",
                                equipment: "home", level: "beginner", type: "cardio", sport: "boxing")
    end

    before do
      create(:exercise, :draft, name: "Global draft")
      create(:exercise, name: "Foreign", organization: other_organization)
    end

    it "lists the published global catalog plus the organization's items, by name, never another organization's" do
      expect(names(described_class)).to eq([ "Press banca", "Sentadilla búlgara" ])
    end

    it "searches the name ignoring accents and case" do
      expect(names(described_class, q: "BULGARA")).to eq([ "Sentadilla búlgara" ])
      expect(names(described_class, q: "%")).to be_empty
    end

    it "filters by status and origin" do
      expect(names(described_class, status: "draft")).to eq([ "Press banca" ])
      expect(names(described_class, origin: "global")).to eq([ "Sentadilla búlgara" ])
      expect(names(described_class, origin: "organization")).to eq([ "Press banca" ])
      expect(names(described_class, origin: "other")).to be_empty
    end

    it "filters by the user's favorites only" do
      create(:library_favorite, user: user, item: global)
      create(:library_favorite, user: create(:user), item: own_draft)

      expect(names(described_class, favorites: "true")).to eq([ "Sentadilla búlgara" ])
      expect(names(described_class, favorites: "false").size).to eq(2)
    end

    it "has no favorites for the staff's support actor (NUTRI-075)" do
      create(:library_favorite, user: user, item: global)
      actor = SupportActor.new(admin: create(:admin), organization: organization)

      result = described_class.new(organization: organization, user: actor).call(favorites: "true")
      expect(result).to be_empty
      expect(described_class.new(organization: organization, user: actor).call.size).to eq(2)
    end

    it "filters by sport, muscle_group, equipment, level and type" do
      { sport: "boxing", muscle_group: "chest", equipment: "home", level: "beginner", type: "cardio" }.each do |key, value|
        expect(names(described_class, key => value)).to eq([ "Press banca" ]), key.to_s
      end
    end
  end

  # NUTRI-115
  describe Library::ExercisesQuery, "sport with shared content" do
    before do
      create(:exercise, name: "Gym", sport: "gym", organization: organization)
      create(:exercise, name: "Strength", sport: "strength")
      create(:exercise, name: "Padel", sport: "padel")
      create(:exercise, name: "Anyone", sport: nil)
    end

    it "lists the strength exercises for gym, not the gym ones for strength" do
      expect(names(described_class, sport: "gym")).to eq(%w[Gym Strength])
      expect(names(described_class, sport: "strength")).to eq(%w[Strength])
    end

    it "matches nothing for an unknown sport" do
      expect(names(described_class, sport: "quidditch")).to be_empty
    end
  end

  describe Library::RecipesQuery do
    let(:egg) { create(:food, allergens: %w[huevo]) }
    let(:nut) { create(:food, allergens: %w[frutos_secos]) }

    before do
      create(:recipe, name: "Tortilla", tags: %w[high_protein vegetarian], kcal: 500, protein: 30, carbs: 10, fat: 30)
        .tap { |r| create(:recipe_food, recipe: r, food: egg) }
      create(:recipe, name: "Granola", tags: %w[vegetarian], kcal: 300, protein: 8, carbs: 40, fat: 12,
                      organization: organization)
        .tap { |r| create(:recipe_food, recipe: r, food: nut) }
      create(:recipe, name: "Rice", tags: [], kcal: 200, protein: 4, carbs: 45, fat: 1)
      create(:recipe, name: "Foreign", organization: other_organization)
    end

    it "lists the library with each recipe's aggregated allergens" do
      recipes = described_class.new(organization: organization, user: user).call({})

      expect(recipes.map(&:name)).to eq(%w[Granola Rice Tortilla])
      expect(recipes.map { |r| r.allergens.sort }).to eq([ %w[frutos_secos], [], %w[huevo] ])
    end

    it "filters by tags (all of them)" do
      expect(names(described_class, tags: "vegetarian")).to eq(%w[Granola Tortilla])
      expect(names(described_class, tags: "vegetarian,high_protein")).to eq(%w[Tortilla])
    end

    it "excludes recipes with any of the given allergens" do
      expect(names(described_class, exclude_allergens: "huevo")).to eq(%w[Granola Rice])
      expect(names(described_class, exclude_allergens: "huevo, frutos_secos")).to eq(%w[Rice])
    end

    it "filters by macro bounds (inclusive), ignoring non-numbers" do
      expect(names(described_class, kcal_min: "300", kcal_max: "500")).to eq(%w[Granola Tortilla])
      expect(names(described_class, protein_min: 10)).to eq(%w[Tortilla])
      expect(names(described_class, carbs_max: 40)).to eq(%w[Granola Tortilla])
      expect(names(described_class, fat_min: 12, fat_max: 12)).to eq(%w[Granola])
      expect(names(described_class, kcal_min: "abc").size).to eq(3)
    end

    # NUTRI-052: franja filter; an untagged recipe fits any slot.
    it "filters by meal type: tagged with it or with no meal tag at all; an unknown one matches nothing" do
      create(:recipe, name: "Porridge", tags: %w[breakfast vegan], organization: organization)
      create(:recipe, name: "Stew", tags: %w[lunch dinner])
      create(:recipe, name: "Untagged", tags: nil)

      expect(names(described_class, meal_type: "breakfast")).to eq(%w[Granola Porridge Rice Tortilla Untagged])
      expect(names(described_class, meal_type: "dinner")).to eq(%w[Granola Rice Stew Tortilla Untagged])
      expect(names(described_class, meal_type: "dinner", tags: "vegetarian")).to eq(%w[Granola Tortilla])
      expect(names(described_class, meal_type: "brunch")).to be_empty
      expect(names(described_class, meal_type: "").size).to eq(6)
    end
  end

  describe Library::FoodsQuery do
    before do
      create(:food, name: "Huevo", allergens: %w[huevo], tags: %w[protein])
      create(:food, name: "Avena", allergens: %w[gluten], tags: %w[prebiotic carbs], organization: organization)
      create(:food, name: "Arroz", allergens: nil, tags: %w[carbs])
      create(:food, name: "Foreign", organization: other_organization)
    end

    it "filters by tags and excluded allergens (foods without allergens stay)" do
      expect(names(described_class)).to eq(%w[Arroz Avena Huevo])
      expect(names(described_class, tags: "carbs")).to eq(%w[Arroz Avena])
      expect(names(described_class, exclude_allergens: "huevo,gluten")).to eq(%w[Arroz])
    end
  end
end
