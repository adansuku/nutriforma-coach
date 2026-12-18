# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::SaveBlockPlan do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:squat) { create(:exercise, name: "Sentadilla", sport: "trail") }
  let(:plank) { create(:exercise, name: "Plancha", sport: "trail", muscle_group: "core") }

  def generation(kind, **brief)
    brief = Ai::Brief.new({ kind: kind }.merge(brief))
    create(:ai_generation, organization: organization, user: coach, kind: kind, count: 1, brief: brief.to_h,
                           model: "claude-sonnet-5-5")
  end

  def save(generation, **plan)
    defaults = { name: "Plan IA", description: "Descripción", root: nil, new_items: {}, sessions: {}, days: {},
                 weeks: {}, program: [], rejected: [], warnings: [] }
    described_class.new(generation, Ai::Brief.from_generation(generation))
                   .call(Ai::Validators::BlockPlan::Result.new(**defaults.merge(plan)))
  end

  def exercise_row(item, sets: 3, new: false)
    { item: item, new: new, name: "x", attributes: { sets: sets, reps: "8", duration_seconds: nil, distance_m: nil,
                                                       intensity: nil, rest_seconds: 60, rounds: nil, notes: nil } }
  end

  def meal_row(recipe, meal_type, servings: 1.0)
    { item: recipe.id, new: false, name: recipe.name, attributes: { servings: servings, meal_type: meal_type, time: "14:00" } }
  end

  describe "a training program" do
    let(:sessions) do
      { "s1" => { name: "Fuerza A", session_type: "strength", rows: [ exercise_row(squat.id), exercise_row(plank.id) ] },
        "s2" => { name: "Rodaje", session_type: nil, rows: [ exercise_row(plank.id, sets: 2) ] } }
    end
    let(:weeks) do
      { "w1" => { name: "Base", slots: [ { day_offset: 0, ref: "s1" }, { day_offset: 3, ref: "s2" } ] },
        "w2" => { name: "Descarga", slots: [ { day_offset: 1, ref: "s2" } ] } }
    end

    it "saves the tree bottom-up as AI drafts, the program's slots every 7 days" do
      result = save(generation("training_program", sport: "trail", weeks: 3), root: :program, sessions: sessions,
                                                                               weeks: weeks, program: %w[w1 w1 w2])
      program = result.block

      expect(program).to have_attributes(kind: "training_program", name: "Plan IA", description: "Descripción",
                                         source: "ai", status: "draft", sport: "trail", created_by_id: coach.id)
      expect(program.slots.map { |slot| [ slot.day_offset, slot.child_block.name ] })
        .to eq([ [ 0, "Base" ], [ 7, "Base" ], [ 14, "Descarga" ] ])
      base = program.slots.first.child_block
      expect(base.slots.map { |slot| [ slot.day_offset, slot.child_block.name ] }).to eq([ [ 0, "Fuerza A" ], [ 3, "Rodaje" ] ])
      strength = base.slots.first.child_block
      expect(strength).to have_attributes(session_type: "strength", sport: "trail", source: "ai", description: nil)
      expect(strength.block_exercises.map { |row| [ row.exercise_id, row.sets, row.rest_seconds ] })
        .to eq([ [ squat.id, 3, 60 ], [ plank.id, 3, 60 ] ])
      expect(Block.where(organization: organization).count).to eq(5)
      expect(result).to have_attributes(item_ids: [], warnings: [])
    end

    it "saves the new exercises the rows use as drafts, pointing the rows at them" do
      outcome = Ai::Validators::Exercise.new(sport: "trail", allowed_metrics: %w[sets reps])
                                        .call("name" => "Zancada", "type" => "strength", "level" => "beginner",
                                              "sport" => "trail", "muscle_group" => "core", "metrics" => %w[sets])
      gen = generation("training_session", sport: "trail")
      result = save(gen, root: "s1", new_items: { "new-1" => outcome },
                         sessions: { "s1" => { name: "S", session_type: nil, rows: [ exercise_row("new-1", new: true) ] } })

      lunge = Exercise.find(result.item_ids.sole)
      expect(lunge).to have_attributes(name: "Zancada", status: "draft", organization_id: organization.id,
                                       created_by_id: coach.id)
      expect(lunge.ai_origin).to include("generation_id" => gen.id)
      expect(result.block).to have_attributes(kind: "training_session", name: "Plan IA")
      expect(result.block.exercises).to eq([ lunge ])
    end

    it "rolls everything back and fails as invalid_output when a block can't be saved" do
      foreign = create(:exercise, :private_item, sport: "trail")
      sessions["s2"][:rows] = [ exercise_row(foreign.id) ]
      allow(Rails.logger).to receive(:info)

      expect do
        save(generation("training_week", sport: "trail", days_per_week: 2), root: "w1", sessions: sessions,
                                                                             weeks: weeks.slice("w1"))
      end.to raise_error(Ai::InvalidOutputError)
      expect(Block.count).to eq(0)
      expect(Rails.logger).to have_received(:info).with(/Ai::SaveBlockPlan/)
    end

    # Test-engineer audit (NUTRI-056): the new library drafts are saved first,
    # so the rollback must take them too.
    it "rolls back the new library drafts too when a later block can't be saved" do
      outcome = Ai::Validators::Exercise.new(sport: "trail", allowed_metrics: %w[sets reps])
                                        .call("name" => "Zancada", "type" => "strength", "level" => "beginner",
                                              "sport" => "trail", "muscle_group" => "core", "metrics" => %w[sets])
      foreign = create(:exercise, :private_item, sport: "trail")
      sessions["s2"][:rows] = [ exercise_row("new-1", new: true), exercise_row(foreign.id) ]

      expect do
        save(generation("training_week", sport: "trail", days_per_week: 2), root: "w1", new_items: { "new-1" => outcome },
                                                                             sessions: sessions, weeks: weeks.slice("w1"))
      end.to raise_error(Ai::InvalidOutputError).and(not_change(Exercise, :count))
      expect(Exercise.where(name: "Zancada")).to be_empty
      expect(Block.count).to eq(0)
    end

    it "leaves created_by empty in staff support mode (no requesting user)" do
      admin = create(:admin)
      gen = create(:ai_generation, organization: organization, user: nil, admin: admin, kind: "training_session",
                                   count: 1, model: "claude-sonnet-5-5",
                                   brief: Ai::Brief.new(kind: "training_session", sport: "trail").to_h)
      result = save(gen, root: "s1", sessions: sessions.slice("s1"))

      expect(result.block).to have_attributes(created_by_id: nil, source: "ai", status: "draft",
                                              organization_id: organization.id)
    end
  end

  describe "nutrition" do
    let(:breakfast) { create(:recipe, name: "Avena", kcal: 400) }
    let(:lunch) { create(:recipe, name: "Arroz", kcal: 700) }
    let(:days) do
      { "d1" => { name: "Lunes", rows: [ meal_row(breakfast, "breakfast"), meal_row(lunch, "lunch", servings: 2.0) ] },
        "d2" => { name: "Martes", rows: [ meal_row(lunch, "lunch") ] } }
    end
    let(:week) { { "w1" => { name: "Semana", slots: [ { day_offset: 0, ref: "d1" }, { day_offset: 1, ref: "d2" } ] } } }

    def day_kcal(block)
      block.block_recipes.includes(:recipe).sum { |row| row.recipe.kcal * row.servings }
    end

    it "scales each day to the kcal target and sets the target on days and the week" do
      result = save(generation("nutrition_week", kcal: 2000), root: "w1", days: days, weeks: week)
      lunes, martes = result.block.slots.map(&:child_block)

      expect(result.block).to have_attributes(kind: "nutrition_week", name: "Plan IA", target: { "kcal" => 2000 }, sport: nil)
      expect([ lunes.target, martes.target ]).to all(eq("kcal" => 2000))
      expect(day_kcal(lunes)).to be_within(40).of(2000)
      expect(day_kcal(martes)).to be_within(40).of(2000)
      expect(lunes.block_recipes.map(&:meal_type)).to eq(%w[breakfast lunch])
      expect(result.warnings).to eq([])
    end

    # Regression: a day left with one low-kcal row (e.g. after dropped rows)
    # scaled past BlockRecipe::MAX_SERVINGS and failed the whole generation.
    it "caps scaled servings at the row maximum and warns instead of failing" do
      coffee = create(:recipe, name: "Café", kcal: 20)
      result = save(generation("nutrition_day", kcal: 2200), root: "d1",
                                                             days: { "d1" => { name: "Lunes", rows: [ meal_row(coffee, "snack") ] } })

      expect(result.block.block_recipes.map(&:servings)).to eq([ BlockRecipe::MAX_SERVINGS.to_f ])
      expect(result.warnings).to eq([ { "code" => "kcal_off_target",
                                        "params" => { "day" => "Lunes", "kcal" => 1000, "target" => 2200 } } ])
    end

    it "keeps the model's servings without a kcal target" do
      result = save(generation("nutrition_day"), root: "d1", days: days.slice("d1"))

      expect(result.block.block_recipes.map(&:servings)).to eq([ 1.0, 2.0 ])
      expect(result.block.target).to be_nil
    end

    it "warns when a day ends more than 5 % off the target, or has no kcal to scale" do
      allow(Nutrition::ScaleServings).to receive(:call) { |servings:, **| servings }
      off = save(generation("nutrition_day", kcal: 2200), root: "d1", days: days.slice("d1"))
      expect(off.warnings).to eq([ { "code" => "kcal_off_target", "params" => { "day" => "Lunes", "kcal" => 1800, "target" => 2200 } } ])

      breakfast.update_columns(kcal: nil)
      lunch.update_columns(kcal: nil)
      allow(Nutrition::ScaleServings).to receive(:call).and_call_original
      none = save(generation("nutrition_day", kcal: 2200), root: "d1", days: days.slice("d1"))
      expect(none.warnings.sole["params"]).to eq("day" => "Lunes", "kcal" => 0, "target" => 2200)
    end
  end
end
