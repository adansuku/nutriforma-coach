# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::FakeClient do
  let(:client) { described_class.new }

  it "returns `count` recipes of 2–4 candidate foods with sensible grams" do
    foods = Array.new(5) { |i| { "id" => "f#{i}", "name" => "F#{i}", "allergens" => [], "kcal_100g" => 100 } }
    brief = Ai::Brief.new(kind: "recipe", count: 4, goal: "recuperar")
    request = Ai::Prompts::Recipes.new(brief, foods: []).request(model: "m").with(context: { brief: brief.to_h, foods: foods })

    response = client.generate(request)
    items = response.data["items"]

    expect(items.size).to eq(4)
    expect(items.map { |item| item["ingredients"].size }).to all(be_between(2, 4))
    expect(items.first["name"]).to eq("Receta IA 1 · recuperar")
    expect(items.flat_map { |item| item["ingredients"].pluck("food_id") }).to all(start_with("f"))
    expect(response).to have_attributes(input_tokens: 1200, output_tokens: 800, model: "m")
  end

  it "returns exercises of the brief's sport with its metrics" do
    brief = Ai::Brief.new(kind: "exercise", sport: "boxing", level: "advanced", count: 2)
    request = Ai::Prompts::Exercises.new(brief, allowed_metrics: %w[rounds rpe work_seconds rest_seconds])
                                    .request(model: "m")

    items = client.generate(request).data["items"]

    expect(items.size).to eq(2)
    expect(items).to all(include("sport" => "boxing", "level" => "advanced", "metrics" => %w[rounds rpe work_seconds]))
  end

  it "produces items the validators accept" do
    brief = Ai::Brief.new(kind: "exercise", sport: "strength", count: 3)
    metrics = Sport.metrics_for("strength")
    items = client.generate(Ai::Prompts::Exercises.new(brief, allowed_metrics: metrics).request(model: "m")).data["items"]
    validator = Ai::Validators::Exercise.new(sport: "strength", allowed_metrics: metrics)

    expect(items.map { |item| validator.call(item) }).to all(be_valid)
  end
end
