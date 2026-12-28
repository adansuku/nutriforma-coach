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

  describe "block plans (NUTRI-056)" do
    let(:organization) { create(:organization) }

    def plan_for(**brief)
      brief = Ai::Brief.new(brief)
      generation = build(:ai_generation, organization: organization, kind: brief.kind, count: 1, brief: brief.to_h)
      task = Ai::BlockTask.new(brief, generation)
      task.validator.call(client.generate(task.request).data)
    end

    context "with library exercises" do
      before do
        %w[legs core back arms chest shoulders full_body].each do |group|
          create(:exercise, name: "Ejercicio #{group}", sport: "trail", muscle_group: group)
        end
      end

      it "plans one session of up to 5 exercises" do
        plan = plan_for(kind: "training_session", sport: "trail")

        expect(plan).to have_attributes(root: "s1", rejected: [], warnings: [], weeks: {}, program: [])
        expect(plan.sessions["s1"][:rows].size).to eq(5)
      end

      it "plans a week of days_per_week sessions on different days" do
        plan = plan_for(kind: "training_week", sport: "trail", days_per_week: 4)

        expect(plan.weeks.values.sole[:slots].map { |slot| slot[:day_offset] }).to eq([ 0, 1, 3, 5 ])
        expect(plan.sessions.size).to eq(3)
        expect(plan).to have_attributes(rejected: [], warnings: [])
      end

      it "plans a program with a lighter week every 4th week, within the level" do
        plan = plan_for(kind: "training_program", sport: "trail", level: "advanced", weeks: 8, days_per_week: 3)

        expect(plan.program).to eq(%w[w1 w1 w1 w2 w1 w1 w1 w2])
        expect(plan.sessions.values.flat_map { |session| session[:rows] }.map { |row| row[:attributes][:sets] }.uniq)
          .to contain_exactly(5, 4)
        expect(plan).to have_attributes(rejected: [], warnings: [])
      end

      it "never uses an excluded muscle group" do
        plan = plan_for(kind: "training_week", sport: "trail", injury_areas: %w[rodilla hombro])
        names = plan.sessions.values.flat_map { |session| session[:rows] }.map { |row| row[:name] }

        expect(names).not_to include("Ejercicio legs", "Ejercicio shoulders", "Ejercicio arms")
      end
    end

    it "proposes new exercises the injuries allow when the library has none" do
      plan = plan_for(kind: "training_session", sport: "trail", injury_areas: %w[rodilla])

      expect(plan.new_items.keys).to eq(%w[new-1 new-2])
      expect(plan.new_items.values.map { |outcome| outcome.attributes[:muscle_group] }).to eq(%w[chest back])
      expect(plan.rejected).to eq([])
    end

    context "with library recipes" do
      before do
        %w[breakfast lunch snack dinner].each { |meal| create(:recipe, name: "Receta #{meal}", tags: [ meal ]) }
      end

      it "plans a day of 4 meals by meal tag" do
        plan = plan_for(kind: "nutrition_day", kcal: 2000)
        rows = plan.days["d1"][:rows]

        expect(rows.map { |row| row[:attributes][:meal_type] }).to eq(%w[breakfast lunch snack dinner])
        expect(rows.map { |row| row[:name] }).to eq([ "Receta breakfast", "Receta lunch", "Receta snack", "Receta dinner" ])
      end

      it "plans a week of 3 distinct days over the 7 days" do
        plan = plan_for(kind: "nutrition_week")

        expect(plan.days.keys).to eq(%w[d1 d2 d3])
        expect(plan.weeks["w1"][:slots].map { |slot| slot[:day_offset] }).to eq((0..6).to_a)
        expect(plan.rejected).to eq([])
      end
    end

    it "proposes new recipes from the candidate foods when the library has none" do
      create_list(:food, 2)
      plan = plan_for(kind: "nutrition_day")

      expect(plan.new_items.keys).to eq(%w[new-1 new-2])
      expect(plan.days["d1"][:rows].size).to eq(4)
    end
  end
end
