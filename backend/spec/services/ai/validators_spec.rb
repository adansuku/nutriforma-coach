# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Validators do
  describe Ai::Validators::Exercise do
    subject(:validator) { described_class.new(sport: "strength", allowed_metrics: %w[sets reps rpe], equipment: "home") }

    let(:item) do
      { "name" => "Sentadilla goblet", "type" => "strength", "muscle_group" => "legs", "equipment" => "gym",
        "sport" => "strength", "level" => "beginner", "metrics" => %w[sets reps] }
    end

    it "accepts a valid exercise and forces the brief's equipment" do
      outcome = validator.call(item)

      expect(outcome).to be_valid
      expect(outcome.attributes).to include(name: "Sentadilla goblet", sport: "strength", equipment: "home",
                                            metrics: %w[sets reps])
    end

    {
      "name" => [ "", "invalid_name" ], "type" => [ "yoga", "invalid_type" ], "level" => [ "pro", "invalid_level" ],
      "sport" => [ "boxing", "sport_mismatch" ], "metrics" => [ %w[rounds], "invalid_metrics" ]
    }.each do |field, (value, reason)|
      it "rejects #{field}=#{value.inspect} with #{reason}" do
        expect(validator.call(item.merge(field => value)).reasons).to eq([ reason ])
      end
    end

    it "rejects names longer than 120 characters and red lines" do
      expect(validator.call(item.merge("name" => "a" * 121)).reasons).to eq(%w[invalid_name])
      expect(validator.call(item.merge("name" => "Plancha que cura el SII")).reasons).to eq(%w[red_line])
    end

    it "rejects something that is not an object" do
      expect(validator.call("nope").reasons).to eq(%w[invalid_item])
    end

    # Test-engineer audit (NUTRI-055).
    it "rejects metrics that are not a list and red lines in the muscle group" do
      expect(validator.call(item.merge("metrics" => "sets")).reasons).to eq(%w[invalid_metrics])
      expect(validator.call(item.merge("muscle_group" => "Diagnóstico lumbar")).reasons).to eq(%w[red_line])
    end

    it "keeps the model's equipment only when the brief sets none and it is a known one" do
      free = described_class.new(sport: "strength", allowed_metrics: %w[sets reps])

      expect(free.call(item).attributes[:equipment]).to eq("gym")
      expect(free.call(item.merge("equipment" => "spaceship")).attributes[:equipment]).to be_nil
    end
  end

  describe Ai::Validators::Recipe do
    subject(:validator) do
      described_class.new(foods: { "f1" => [], "f2" => %w[huevo] }, forbidden_allergens: %w[gluten], tags: %w[gluten_free])
    end

    let(:item) do
      { "name" => "Bol de arroz", "base_servings" => 2, "instructions" => "1. Cuece el arroz.",
        "ingredients" => [ { "food_id" => "F1", "quantity_g" => 150 }, { "food_id" => "f2", "quantity_g" => 60.5 } ] }
    end

    it "accepts a valid recipe, sets the backend tags and normalizes food ids" do
      outcome = validator.call(item)

      expect(outcome).to be_valid
      expect(outcome.attributes).to include(name: "Bol de arroz", base_servings: 2, tags: %w[gluten_free])
      expect(outcome.ingredients).to eq([ { food_id: "f1", quantity_g: 150 }, { food_id: "f2", quantity_g: 60.5 } ])
    end

    it "checks servings (1–12), name, instructions (≤ 4000) and red lines" do
      expect(validator.call(item.merge("base_servings" => 13)).reasons).to eq(%w[invalid_servings])
      expect(validator.call(item.merge("base_servings" => 0)).reasons).to eq(%w[invalid_servings])
      expect(validator.call(item.merge("name" => " ")).reasons).to eq(%w[invalid_name])
      expect(validator.call(item.merge("instructions" => "a" * 4001)).reasons).to eq(%w[invalid_instructions])
      expect(validator.call(item.merge("instructions" => "Apta para dieta low-FODMAP")).reasons).to eq(%w[red_line])
    end

    it "checks the ingredients: 1–15, candidate foods only, 1–1000 g" do
      expect(validator.call(item.merge("ingredients" => [])).reasons).to eq(%w[invalid_ingredient_count])
      sixteen = Array.new(16) { { "food_id" => "f1", "quantity_g" => 10 } }
      expect(validator.call(item.merge("ingredients" => sixteen)).reasons).to eq(%w[invalid_ingredient_count])
      unknown = [ { "food_id" => "zzz", "quantity_g" => 10 } ]
      expect(validator.call(item.merge("ingredients" => unknown)).reasons).to eq(%w[unknown_food])
      too_much = [ { "food_id" => "f1", "quantity_g" => 1001 } ]
      expect(validator.call(item.merge("ingredients" => too_much)).reasons).to eq(%w[invalid_quantity])
      zero = [ { "food_id" => "f1", "quantity_g" => 0 } ]
      expect(validator.call(item.merge("ingredients" => zero)).reasons).to eq(%w[invalid_quantity])
    end

    it "rejects an ingredient carrying a forbidden allergen" do
      strict = described_class.new(foods: { "f1" => %w[gluten] }, forbidden_allergens: %w[gluten], tags: [])

      expect(strict.call(item.merge("ingredients" => [ { "food_id" => "f1", "quantity_g" => 50 } ])).reasons)
        .to eq(%w[allergen])
    end

    # Test-engineer audit (NUTRI-055): the model's types are never coerced.
    it "rejects quantities and servings given as strings, and ingredient rows that are not objects" do
      as_text = [ { "food_id" => "f1", "quantity_g" => "150" } ]
      expect(validator.call(item.merge("ingredients" => as_text)).reasons).to eq(%w[invalid_quantity])
      expect(validator.call(item.merge("base_servings" => "2")).reasons).to eq(%w[invalid_servings])
      mixed = [ { "food_id" => "f1", "quantity_g" => 10 }, "f2" ]
      expect(validator.call(item.merge("ingredients" => mixed)).reasons).to eq(%w[invalid_ingredient_count])
      expect(validator.call(item.merge("ingredients" => "f1")).reasons).to eq(%w[invalid_ingredient_count])
    end

    it "lists every reason of an item at once, red lines in the name included" do
      bad = item.merge("name" => "Batido que cura el SIBO", "base_servings" => 0,
                       "ingredients" => [ { "food_id" => "zzz", "quantity_g" => 5000 } ])

      expect(validator.call(bad).reasons).to contain_exactly("invalid_servings", "red_line", "unknown_food", "invalid_quantity")
    end
  end
end
