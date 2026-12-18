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

  it "has a prompt version for ai_origin" do
    expect(described_class::PROMPT_VERSION).to be_present
  end
end
