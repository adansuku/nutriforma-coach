# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: point edits of a client's plan (not operations, not undoable).
RSpec.describe "Calendar point edits" do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:block) { create(:block, organization: organization) }
  let(:plan) { create(:training_plan, user: client) }
  let(:session) do
    create(:session, training_plan: plan, origin: "coach", source_block_id: block.id).tap do |row|
      create(:session_exercise, session: row, position: 0)
    end
  end
  let(:meal_plan) { create(:nutrition_plan, user: client) }
  let(:meal) { create(:meal, nutrition_plan: meal_plan, origin: "coach", source_block_id: block.id) }

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  describe Calendar::EditSession do
    def edit(attributes: {}, exercises: nil, on: session)
      described_class.new(organization: organization, coach_client: link, session: on, attributes: attributes,
                          exercises: exercises).call
    end

    it "edits the columns, keeping origin and source block" do
      edited = edit(attributes: { name: "Tirada", type: "long_run", duration_minutes: 90, notes: "Suave",
                                  sport: "trail", origin: "ai" })

      expect(edited).to have_attributes(name: "Tirada", type: "long_run", duration_minutes: 90, notes: "Suave",
                                        sport: "trail", origin: "coach", source_block_id: block.id)
    end

    it "replaces the exercise list in order with every prescription field" do
      global = create(:exercise)
      own = create(:exercise, :private_item, organization: organization, status: "draft")

      edited = edit(exercises: [
        { "exercise_id" => own.id, "sets" => 5, "reps" => "5", "rpe" => 8, "rest_seconds" => 120 },
        { exercise_id: global.id, duration_seconds: 600, distance_m: 2000, intensity: "Z2", rounds: 1,
          notes: "fácil", metrics: { "pace" => "5:30" } }
      ])

      expect(edited.session_exercises.map(&:exercise_id)).to eq([ own.id, global.id ])
      expect(edited.session_exercises.first).to have_attributes(sets: 5, reps: "5", rpe: 8, rest_seconds: 120,
                                                                position: 0, metrics: {})
      expect(edited.session_exercises.last).to have_attributes(duration_seconds: 600, distance_m: 2000, intensity: "Z2",
                                                               rounds: 1, notes: "fácil", position: 1,
                                                               metrics: { "pace" => "5:30" })
    end

    it "empties the list with []" do
      expect(edit(exercises: []).session_exercises).to be_empty
    end

    it "refuses exercises out of the organization's library" do
      foreign = create(:exercise, :private_item)
      draft_global = create(:exercise, :draft)

      expect { edit(exercises: [ { exercise_id: foreign.id } ]) }.to error_code("exercise_not_available")
      expect { edit(exercises: [ { exercise_id: draft_global.id } ]) }.to error_code("exercise_not_available")
      expect { edit(exercises: [ { exercise_id: "nope" } ]) }.to error_code("exercise_not_available")
      expect { edit(exercises: "x") }.to error_code("invalid_exercises")
      expect(session.session_exercises.count).to eq(1)
    end

    it "validates the type, the sport and the rows" do
      expect { edit(attributes: { type: "yoga" }) }.to raise_error(ActiveRecord::RecordInvalid)
      expect { edit(attributes: { sport: "chess" }) }.to error_code("invalid_sport")
      expect { edit(exercises: [ { exercise_id: create(:exercise).id, metrics: "x" } ]) }
        .to raise_error(ActiveRecord::RecordInvalid)
      expect(session.session_exercises.count).to eq(1)
    end

    it "doesn't touch another user's session and refuses an inactive link" do
      expect { edit(on: create(:session)) }.to raise_error(ActiveRecord::RecordNotFound)

      link.update!(status: "archived", archived_at: Time.current)
      expect { edit(attributes: { name: "x" }) }.to error_code("client_not_active")
    end

    it "never changes the block it came from" do
      expect { edit(attributes: { name: "Otra" }) }.not_to(change { block.reload.attributes })
    end
  end

  describe Calendar::EditMeal do
    def edit(on: meal, **attributes)
      described_class.new(organization: organization, coach_client: link, meal: on, attributes: attributes).call
    end

    def recipe_with(allergens: [], tags: [], **attributes)
      create(:recipe, tags: tags, **attributes).tap do |recipe|
        create(:recipe_food, recipe: recipe, food: create(:food, allergens: allergens)) if allergens.any?
      end
    end

    it "edits the meal, keeping origin and source block" do
      own = create(:recipe, :private_item, organization: organization)

      result = edit(recipe_id: own.id, servings: "1.5", type: "dinner", time: "20:45", notes: "Sin sal")

      expect(result.meal).to have_attributes(recipe_id: own.id, servings: 1.5, type: "dinner", time: "20:45",
                                             notes: "Sin sal", origin: "coach", source_block_id: block.id)
      expect(result.warnings).to eq([])
    end

    it "refuses a recipe with an allergen of the client and warns on a diet mismatch" do
      create(:profile, user: client, allergies: %w[marisco], diet_prefs: %w[vegetarian])

      expect { edit(recipe_id: recipe_with(allergens: %w[marisco]).id) }.to error_code("allergen_conflict")
      result = edit(recipe_id: recipe_with(tags: %w[high_protein]).id)
      expect(result.warnings.map { |warning| warning[:code] }).to eq(%w[diet_mismatch])
    end

    it "validates the recipe, servings and columns" do
      expect { edit(recipe_id: create(:recipe, :private_item).id) }.to error_code("recipe_not_available")
      expect { edit(recipe_id: create(:recipe, :draft).id) }.to error_code("recipe_not_available")
      expect { edit(servings: 0) }.to error_code("invalid_servings")
      expect { edit(servings: "a") }.to error_code("invalid_servings")
      expect { edit(time: "25:00") }.to raise_error(ActiveRecord::RecordInvalid)
      expect { edit(type: "brunch") }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "doesn't touch another user's meal" do
      expect { edit(notes: "x", on: create(:meal)) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe Calendar::DeleteItem do
    def delete(item)
      described_class.new(organization: organization, coach_client: link, item: item).call
    end

    it "deletes a session with its exercises, and a meal" do
      exercise_ids = session.session_exercises.pluck(:id)

      delete(session)
      delete(meal)

      expect([ Session.exists?(session.id), Meal.exists?(meal.id) ]).to eq([ false, false ])
      expect(SessionExercise.where(id: exercise_ids)).to be_empty
      expect(CalendarOperation.count).to eq(0)
    end

    it "refuses a completed item" do
      create(:completion, user: client, kind: "meal", entity_id: meal.id, plan_id: meal_plan.id)

      expect { delete(meal) }.to error_code("completed_item")
      expect(Meal.exists?(meal.id)).to be(true)
    end

    it "doesn't touch another user's item" do
      expect { delete(create(:session)) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
