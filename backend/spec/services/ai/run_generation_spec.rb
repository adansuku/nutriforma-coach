# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::RunGeneration do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let!(:foods) { Array.new(4) { |i| create(:food, name: "Alimento #{i}", allergens: []) } }

  # A client answering `data` (or raising `error`) with fixed usage.
  # `client_answering("items" => [...])` passes the answer as string-keyed options.
  def client_answering(error: nil, **data)
    Class.new do
      define_method(:generate) do |request|
        raise error if error

        Ai::Response.new(data: data, input_tokens: 1000, output_tokens: 400, model: request.model)
      end
    end.new
  end

  def recipe(name, food_id: foods.first.id, grams: 100)
    { "name" => name, "base_servings" => 1, "instructions" => "1. Mezcla.",
      "ingredients" => [ { "food_id" => food_id, "quantity_g" => grams } ] }
  end

  def generation(**attributes)
    create(:ai_generation, organization: organization, user: coach, count: 3, **attributes)
  end

  it "saves every valid item as a draft and succeeds" do
    gen = generation
    described_class.call(gen, client: client_answering("items" => [ recipe("A"), recipe("B"), recipe("C") ]))

    expect(gen.reload).to have_attributes(status: "succeeded", error_code: nil, rejected: [])
    expect(gen.started_at).to be_present
    expect(gen.finished_at).to be_present
    expect(gen.items.map(&:name)).to contain_exactly("A", "B", "C")
    expect(gen.items).to all(have_attributes(status: "draft", organization_id: organization.id, created_by_id: coach.id))
    expect(gen.items.first.ai_origin).to include("generation_id" => gen.id, "model" => "claude-haiku-5-5",
                                                 "prompt_version" => Ai::Prompts::PROMPT_VERSION)
  end

  it "is partial when some items are rejected, listing why" do
    gen = generation
    items = [ recipe("Buena"), recipe("Cura el SII"), recipe("Inventada", food_id: SecureRandom.uuid) ]
    described_class.call(gen, client: client_answering("items" => items))

    expect(gen.reload.status).to eq("partial")
    expect(gen.item_ids.size).to eq(1)
    expect(gen.rejected).to eq([ { "index" => 1, "name" => "Cura el SII", "reasons" => %w[red_line] },
                                 { "index" => 2, "name" => "Inventada", "reasons" => %w[unknown_food] } ])
  end

  it "is partial when the model returns fewer items, and ignores extra ones" do
    fewer = generation
    described_class.call(fewer, client: client_answering("items" => [ recipe("Sola") ]))
    expect(fewer.reload).to have_attributes(status: "partial")

    more = generation(count: 1)
    described_class.call(more, client: client_answering("items" => [ recipe("1"), recipe("2") ]))
    expect(more.reload).to have_attributes(status: "succeeded")
    expect(more.item_ids.size).to eq(1)
  end

  it "fails with invalid_output when nothing is valid, still recording the usage" do
    gen = generation
    expect { described_class.call(gen, client: client_answering("items" => [ recipe("") ])) }
      .to change(AiUsage, :count).by(1)

    expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output", item_ids: [])
    expect(Recipe.count).to eq(0)
  end

  it "fails with invalid_output when the answer has no item list" do
    gen = generation
    described_class.call(gen, client: client_answering("nope" => true))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output")
  end

  it "records the usage with its estimated cost" do
    gen = generation
    described_class.call(gen, client: client_answering("items" => [ recipe("A") ]))

    expect(AiUsage.sole).to have_attributes(organization_id: organization.id, ai_generation_id: gen.id,
                                            model: "claude-haiku-5-5", input_tokens: 1000, output_tokens: 400,
                                            cost_usd: BigDecimal("0.0003"))
  end

  it "records an unknown model at cost 0 and logs it" do
    gen = generation(model: "claude-unknown")
    allow(Rails.logger).to receive(:warn)
    described_class.call(gen, client: client_answering("items" => [ recipe("A") ]))

    expect(AiUsage.sole.cost_usd).to eq(0)
    expect(Rails.logger).to have_received(:warn).with(/no price for model "claude-unknown"/)
  end

  it "fails with refused on a refusal, recording the tokens spent" do
    gen = generation
    refusal = Ai::RefusedError.new("refused", input_tokens: 40, output_tokens: 2, model: "claude-haiku-5-5")
    described_class.call(gen, client: client_answering(error: refusal))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "refused")
    expect(AiUsage.sole).to have_attributes(input_tokens: 40, output_tokens: 2)
  end

  it "fails with client_error on an API error, with no usage" do
    gen = generation
    described_class.call(gen, client: client_answering(error: Ai::ClientError.new("down")))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "client_error")
    expect(AiUsage.count).to eq(0)
  end

  it "never stays running after an unexpected exception" do
    gen = generation
    allow(Rails.error).to receive(:report)
    described_class.call(gen, client: client_answering(error: RuntimeError.new("boom")))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "client_error")
    expect(gen.finished_at).to be_present
    expect(Rails.error).to have_received(:report).with(an_instance_of(RuntimeError), hash_including(handled: true))
  end

  it "fails with quota_exceeded when the quota ran out after queueing, without calling the AI" do
    organization.update!(ai_monthly_token_limit: 10)
    create(:ai_usage, organization: organization, input_tokens: 10, output_tokens: 0)
    gen = generation
    client = client_answering("items" => [])
    allow(client).to receive(:generate)

    described_class.call(gen, client: client)

    expect(gen.reload).to have_attributes(status: "failed", error_code: "quota_exceeded")
    expect(client).not_to have_received(:generate)
  end

  it "leaves a generation that is not queued untouched" do
    gen = generation(status: "succeeded")

    expect { described_class.call(gen, client: client_answering(error: RuntimeError.new)) }
      .not_to(change { gen.reload.updated_at })
  end

  describe "generation_done notice" do
    it "tells the coach who asked, once" do
      gen = generation
      described_class.call(gen, client: client_answering("items" => [ recipe("A") ]))

      expect(coach.notices.sole).to have_attributes(kind: "generation_done", dedupe_key: "generation_done:#{gen.id}")
      expect(coach.notices.sole.payload).to include("generation_id" => gen.id, "status" => "partial", "count" => 1,
                                                    "generation_kind" => "recipe")
    end

    it "is also sent when the generation fails" do
      described_class.call(generation, client: client_answering(error: Ai::ClientError.new("down")))

      expect(coach.notices.sole.payload).to include("status" => "failed", "count" => 0)
    end

    it "is not sent for staff generations (no requesting user)" do
      gen = create(:ai_generation, :global, count: 1)
      described_class.call(gen, client: client_answering("items" => [ recipe("A") ]))

      expect(Notice.count).to eq(0)
    end
  end

  describe "staff (global) generations" do
    it "creates global drafts with no author and computed macros" do
      gen = create(:ai_generation, :global, count: 1)
      described_class.call(gen, client: client_answering("items" => [ recipe("Global", grams: 200) ]))

      recipe = Recipe.find(gen.reload.item_ids.sole)
      expect(recipe).to have_attributes(organization_id: nil, created_by_id: nil, status: "draft",
                                        kcal: 200, protein: 10.0, carbs: 30.0, fat: 4.0)
      expect(recipe.recipe_foods.sole).to have_attributes(food_id: foods.first.id, quantity_g: 200)
      expect(AiUsage.sole.organization_id).to be_nil
    end

    it "creates global exercise drafts" do
      gen = create(:ai_generation, :global, :exercise, count: 2)
      described_class.call(gen, client: Ai::FakeClient.new)

      expect(gen.reload.status).to eq("succeeded")
      expect(Exercise.where(id: gen.item_ids)).to all(have_attributes(organization_id: nil, sport: "strength",
                                                                      level: "beginner", equipment: "gym",
                                                                      status: "draft"))
    end
  end

  it "creates organization exercise drafts with the fake client" do
    gen = generation(kind: "exercise", count: 2, brief: { "sport" => "boxing", "level" => "beginner" })
    described_class.call(gen, client: Ai::FakeClient.new)

    exercises = Exercise.where(id: gen.reload.item_ids)
    expect(exercises.size).to eq(2)
    expect(exercises).to all(have_attributes(organization_id: organization.id, sport: "boxing", status: "draft"))
    expect(exercises.flat_map(&:metrics) - Sport.metrics_for("boxing")).to be_empty
    expect(exercises).to all(be_ai_generated)
  end

  # Test-engineer audit (NUTRI-055): boundaries not pinned above.
  describe "nothing outside the candidate foods is ever saved" do
    let(:other_organization) { create(:organization) }

    it "rejects another organization's private food, a draft food and a gluten food in a gluten-free brief" do
      foreign = create(:food, :private_item, organization: other_organization, name: "Ajeno", allergens: [])
      draft = create(:food, name: "Borrador", status: "draft", allergens: [])
      gluten = create(:food, name: "Pan", allergens: %w[gluten])
      gen = generation(brief: { "diet" => %w[gluten_free], "excluded_allergens" => [] })
      items = [ recipe("Ajena", food_id: foreign.id), recipe("Borrador", food_id: draft.id),
                recipe("Con pan", food_id: gluten.id) ]

      expect { described_class.call(gen, client: client_answering("items" => items)) }.not_to change(Recipe, :count)

      expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output", item_ids: [])
      expect(gen.rejected.pluck("reasons")).to all(eq(%w[unknown_food]))
      expect(RecipeFood.where(food_id: [ foreign.id, draft.id, gluten.id ])).to be_empty
    end

    it "keeps staff (global) generations to the global published catalog" do
      private_food = create(:food, :private_item, organization: organization, name: "Privado", allergens: [])
      gen = create(:ai_generation, :global, count: 2)
      items = [ recipe("Global"), recipe("Privada", food_id: private_food.id) ]

      described_class.call(gen, client: client_answering("items" => items))

      expect(gen.reload.status).to eq("partial")
      expect(gen.rejected).to eq([ { "index" => 1, "name" => "Privada", "reasons" => %w[unknown_food] } ])
      expect(Recipe.find(gen.item_ids.sole).foods).to eq([ foods.first ])
    end

    it "rejects exercises of another sport or with metrics the sport does not track" do
      gen = generation(kind: "exercise", count: 3, brief: { "sport" => "strength" })
      base = { "type" => "strength", "level" => "beginner", "sport" => "strength", "metrics" => %w[sets reps] }
      items = [ base.merge("name" => "Válido"), base.merge("name" => "Boxeo", "sport" => "boxing"),
                base.merge("name" => "Rondas", "metrics" => %w[rounds]) ]

      described_class.call(gen, client: client_answering("items" => items))

      expect(gen.reload).to have_attributes(status: "partial")
      expect(Exercise.find(gen.item_ids.sole).name).to eq("Válido")
      expect(gen.rejected).to eq([ { "index" => 1, "name" => "Boxeo", "reasons" => %w[sport_mismatch] },
                                   { "index" => 2, "name" => "Rondas", "reasons" => %w[invalid_metrics] } ])
    end
  end

  it "fails with invalid_output on a malformed (but billed) answer, recording its usage" do
    gen = generation
    truncated = Ai::InvalidOutputError.new("truncated", input_tokens: 700, output_tokens: 16_000, model: "claude-haiku-5-5")
    described_class.call(gen, client: client_answering(error: truncated))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output")
    expect(AiUsage.sole).to have_attributes(organization_id: organization.id, input_tokens: 700, output_tokens: 16_000)
  end

  it "never limits a staff (global) generation, however much was spent" do
    create(:ai_usage, organization: nil, input_tokens: 50_000_000, output_tokens: 0)
    gen = create(:ai_generation, :global, count: 1)

    described_class.call(gen, client: client_answering("items" => [ recipe("Global") ]))

    expect(gen.reload.status).to eq("succeeded")
  end

  it "never stays running when the quota check itself raises" do
    gen = generation
    allow(Rails.error).to receive(:report)
    allow(Ai::Quota).to receive(:new).and_raise(ActiveRecord::ConnectionNotEstablished, "db gone")

    described_class.call(gen, client: client_answering("items" => [ recipe("A") ]))

    expect(gen.reload).to have_attributes(status: "failed", error_code: "client_error")
    expect(gen.finished_at).to be_present
  end

  it "does not run again a generation another worker already claimed (stale queued copy)" do
    gen = generation
    AiGeneration.where(id: gen.id).update_all(status: "running", started_at: Time.current)
    client = client_answering("items" => [ recipe("A") ])
    allow(client).to receive(:generate).and_call_original

    described_class.call(gen, client: client)

    expect(client).not_to have_received(:generate)
    expect(gen.reload.status).to eq("running")
    expect(AiUsage.count).to eq(0)
  end

  it "leaves a running generation untouched (duplicate job delivery)" do
    gen = generation(status: "running")
    client = client_answering("items" => [ recipe("A") ])
    allow(client).to receive(:generate).and_call_original

    described_class.call(gen, client: client)

    expect(client).not_to have_received(:generate)
    expect(gen.reload).to have_attributes(status: "running", item_ids: [])
  end

  describe "block generations (NUTRI-056)" do
    let!(:exercises) { Array.new(3) { |i| create(:exercise, name: "Ejercicio #{i}", sport: "trail", muscle_group: "core") } }

    def week_generation(**brief)
      create(:ai_generation, organization: organization, user: coach, kind: "training_week", count: 1,
                             model: "claude-sonnet-5-5",
                             brief: { "sport" => "trail", "level" => "intermediate", "days_per_week" => 2 }.merge(brief.stringify_keys))
    end

    def row(item, sets: 3)
      { "item" => item, "sets" => sets, "reps" => "10", "duration_seconds" => nil, "distance_m" => nil,
        "intensity" => nil, "rest_seconds" => 60, "rounds" => nil, "notes" => nil }
    end

    def week_plan(rows)
      { "name" => "Semana IA", "description" => nil, "new_exercises" => [], "new_recipes" => [], "days" => [],
        "program" => [], "sessions" => [ { "ref" => "s1", "name" => "Fuerza", "session_type" => "strength", "exercises" => rows } ],
        "weeks" => [ { "ref" => "w1", "name" => "Semana", "slots" => [ { "day_offset" => 0, "ref" => "s1" },
                                                                       { "day_offset" => 2, "ref" => "s1" } ] } ] }
    end

    it "saves the block tree, succeeds and tells the coach with the block id" do
      gen = week_generation
      described_class.call(gen, client: Ai::FakeClient.new)

      expect(gen.reload).to have_attributes(status: "succeeded", error_code: nil, rejected: [], warnings: [], item_ids: [])
      expect(gen.block).to have_attributes(kind: "training_week", source: "ai", status: "draft")
      expect(coach.notices.sole.payload).to include("block_id" => gen.block_id, "generation_kind" => "training_week",
                                                    "status" => "succeeded", "count" => 1)
      expect(AiUsage.sole).to have_attributes(model: "claude-sonnet-5-5", ai_generation_id: gen.id)
    end

    it "is partial when rows are dropped, keeping the warnings" do
      gen = week_generation(days_per_week: 3)
      described_class.call(gen, client: client_answering(**week_plan([ row(exercises.first.id, sets: 6), row("inventado") ])))

      expect(gen.reload.status).to eq("partial")
      expect(gen.rejected).to eq([ { "index" => 0, "name" => "Fuerza · inventado", "reasons" => %w[unknown_item] } ])
      expect(gen.warnings.pluck("code")).to contain_exactly("sets_above_level", "days_per_week_mismatch")
      expect(gen.block.slots.first.child_block.block_exercises.size).to eq(1)
    end

    it "fails with invalid_output on a broken structure, recording the usage and saving nothing" do
      gen = week_generation
      described_class.call(gen, client: client_answering(**week_plan([ row("inventado") ])))

      expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output", block_id: nil)
      expect(Block.count).to eq(0)
      expect(AiUsage.count).to eq(1)
    end

    it "fails with invalid_output and rolls back when the tree can't be saved" do
      gen = week_generation
      too_many = Array.new(3) { create(:exercise, sport: "trail") }
      allow(Blocks::SaveBlock).to receive(:create).and_call_original
      allow(Blocks::SaveBlock).to receive(:create).with(hash_including(attributes: hash_including(kind: "training_week")))
                                                  .and_raise(ActiveRecord::RecordInvalid.new(Block.new))
      described_class.call(gen, client: client_answering(**week_plan(too_many.map { |exercise| row(exercise.id) })))

      expect(gen.reload).to have_attributes(status: "failed", error_code: "invalid_output")
      expect(Block.count).to eq(0)
    end

    # Test-engineer audit (NUTRI-056): the notice counts the drafts to review,
    # the block plus the new library items it needed.
    it "counts the block and its new library drafts in the notice" do
      Exercise.where(id: exercises.map(&:id)).delete_all
      gen = week_generation
      described_class.call(gen, client: Ai::FakeClient.new)

      expect(gen.reload.status).to eq("succeeded")
      expect(gen.item_ids).to be_present
      expect(gen.items).to all(have_attributes(status: "draft", created_by_id: coach.id))
      expect(coach.notices.sole.payload).to include("block_id" => gen.block_id, "count" => gen.item_ids.size + 1)
    end

    it "sends no notice and leaves the block without author in staff support mode" do
      gen = week_generation
      gen.update!(user: nil, admin: create(:admin))
      described_class.call(gen, client: Ai::FakeClient.new)

      expect(gen.reload.status).to eq("succeeded")
      expect(gen.block.created_by_id).to be_nil
      expect(Notice.count).to eq(0)
    end

    it "loses the block link, not the generation, when the block is deleted" do
      gen = week_generation
      described_class.call(gen, client: Ai::FakeClient.new)

      gen.reload.block.destroy!
      expect(gen.reload.block_id).to be_nil
    end
  end
end
