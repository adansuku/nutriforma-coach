# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Prompts do
  # Every object of a structured-output schema must close its properties and
  # avoid the unsupported numeric/length bounds.
  def each_object(schema, &block)
    return unless schema.is_a?(Hash)

    yield schema if schema[:type] == "object"
    schema.each_value do |value|
      Array.wrap(value).each { |child| each_object(child, &block) }
    end
  end

  def expect_valid_schema(schema)
    each_object(schema) do |object|
      expect(object[:additionalProperties]).to be(false)
      expect(object[:required]).to match_array(object[:properties].keys.map(&:to_s))
    end
    expect(schema.to_json).not_to match(/minimum|maximum|minLength|maxLength/)
  end

  def expect_red_lines(system)
    expect(system).to include("SIBO", "low-FODMAP", "microbiota", "treat, cure or prevent", "diagnose")
  end

  describe Ai::Prompts::Exercises do
    let(:brief) { Ai::Brief.new(kind: "exercise", sport: "boxing", level: "beginner", count: 3, goal: "potencia") }
    let(:request) { described_class.new(brief, allowed_metrics: %w[rounds rpe]).request(model: "claude-haiku-5-5") }

    it "builds a Spanish-content request with the red lines and the brief's constraints" do
      expect(request.task).to eq(:exercises)
      expect(request.model).to eq("claude-haiku-5-5")
      expect_red_lines(request.system)
      expect(request.system).to include("Spanish")
      expect(request.prompt).to include("exactly 3", '"boxing"', "rounds, rpe", "Level: beginner", "Goal: potencia")
    end

    it "constrains the schema to the sport, level and metrics" do
      item = request.schema.dig(:properties, :items, :items, :properties)

      expect(item[:sport][:enum]).to eq(%w[boxing])
      expect(item[:level][:enum]).to eq(%w[beginner])
      expect(item[:metrics][:items][:enum]).to eq(%w[rounds rpe])
      expect_valid_schema(request.schema)
    end
  end

  describe Ai::Prompts::Recipes do
    let(:food) { create(:food, name: "Arroz", allergens: [], kcal_100g: 130.4) }
    let(:egg) { create(:food, name: "Huevo", allergens: %w[huevo], kcal_100g: 155) }
    let(:brief) do
      Ai::Brief.new(kind: "recipe", diet: %w[gluten_free], excluded_allergens: %w[marisco], meal_type: "lunch", count: 5)
    end
    let(:request) { described_class.new(brief, foods: [ food, egg ]).request(model: "m") }

    it "lists the candidate foods as id | name | allergens | kcal/100g and asks for their ids" do
      expect(request.prompt).to include("#{food.id} | Arroz | - | 130", "#{egg.id} | Huevo | huevo | 155")
      expect(request.prompt).to include("food_id", "quantity_g", "never invent foods")
      expect(request.context[:foods].pluck("id")).to eq([ food.id, egg.id ])
    end

    it "includes the diet, the forbidden allergens, the meal and the red lines" do
      expect(request.prompt).to include("Diet: gluten_free", "Excluded allergens: marisco, gluten", "Meal: lunch")
      expect_red_lines(request.system)
    end

    it "has a valid structured-output schema" do
      expect_valid_schema(request.schema)
    end
  end

  describe Ai::Prompts::Blocks do
    let(:organization) { create(:organization) }

    def request_for(**brief)
      brief = Ai::Brief.new(brief)
      described_class.new(Ai::BlockContext.new(brief, organization)).request(model: "claude-sonnet-5-5")
    end

    context "with a training program" do
      let!(:plank) { create(:exercise, name: "Plancha", sport: "trail", muscle_group: "core", equipment: "home", level: "beginner") }
      let(:request) do
        request_for(kind: "training_program", sport: "trail", level: "intermediate", weeks: 8, days_per_week: 4,
                    injury_areas: %w[rodilla], goal: "50 km")
      end

      before { create(:exercise, name: "Sentadilla", sport: "trail", muscle_group: "legs") }

      it "lists the candidate exercises as id | name | muscle_group | equipment | level, without injured groups" do
        expect(request.task).to eq(:blocks)
        expect(request.model).to eq("claude-sonnet-5-5")
        expect(request.prompt).to include("#{plank.id} | Plancha | core | home | beginner")
        expect(request.prompt).not_to include("Sentadilla")
        expect(request.context[:exercises].pluck("id")).to eq([ plank.id ])
      end

      it "states the brief and the program rules, with the red lines in the system prompt" do
        expect_red_lines(request.system)
        expect(request.prompt).to include("Sport: trail", "Weeks: 8", "Days per week: 4", "Injured areas: rodilla",
                                          "Goal: 50 km", "exactly 8 week refs", "4 sessions on different days",
                                          "at most 10 %", "every 4th week is a lighter one", "3-4 sets",
                                          "muscle groups: legs", "never invent ids")
        expect(request.context).to include(sets_range: [ 3, 4 ], deload_every_weeks: 4, excluded_groups: %w[legs])
      end

      it "has a valid structured-output schema with nullable prescription values" do
        schema = request.schema
        row = schema.dig(:properties, :sessions, :items, :properties, :exercises, :items, :properties)

        expect_valid_schema(schema)
        expect(schema[:required]).to match_array(%w[name description new_exercises new_recipes sessions days weeks program])
        expect(row[:sets]).to eq(anyOf: [ { type: "integer" }, { type: "null" } ])
        expect(schema.dig(:properties, :new_exercises, :items, :properties, :sport, :enum)).to eq(%w[trail])
      end
    end

    context "with a nutrition day" do
      let!(:salad) { create(:recipe, name: "Ensalada", tags: %w[gluten_free lunch], kcal: 420.4) }
      let!(:rice) { create(:food, name: "Arroz", allergens: [], kcal_100g: 130) }
      let(:request) { request_for(kind: "nutrition_day", diet: %w[gluten_free], kcal: 2200, meals_per_day: 4) }

      before { create(:recipe, name: "Tostada", tags: %w[breakfast]) }

      it "lists the candidate recipes and foods, and leaves kcal to the backend" do
        expect(request.prompt).to include("#{salad.id} | Ensalada | lunch | 420 | -", "#{rice.id} | Arroz | - | 130")
        expect(request.prompt).not_to include("Tostada")
        expect(request.prompt).to include("kcal per day: 2200", "scales the servings to 2200 kcal", "Plan 4 meals per day",
                                          "Exactly one day")
        expect_valid_schema(request.schema)
      end
    end
  end

  it "has a prompt version for ai_origin" do
    expect(described_class::PROMPT_VERSION).to be_present
  end
end
