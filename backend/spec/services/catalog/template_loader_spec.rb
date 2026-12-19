# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: the global block templates of db/catalog/templates.
RSpec.describe Catalog::TemplateLoader do
  let!(:squat) { create(:exercise, name: "Sentadilla") }
  let!(:row) { create(:exercise, name: "Remo") }
  let!(:oats) { create(:recipe, name: "Avena") }

  let(:session) do
    { key: "full-body", kind: "training_session", name: "Full body", description: "Todo el cuerpo",
      session_type: "strength", tags: [ "fuerza" ],
      exercises: [ { exercise: "Sentadilla", sets: 3, reps: "10", metrics: { rpe: 7 } }, { exercise: "Remo", sets: 3 } ] }
  end
  # Parents first, on purpose: the order in the files doesn't matter.
  let(:templates) do
    [ { key: "month", kind: "training_program", name: "Mes", slots: [ { day: 0, block: "week" }, { day: 7, block: "week" } ] },
      { key: "week", kind: "training_week", name: "Semana",
        slots: [ { day: 2, block: "full-body" }, { day: 0, block: "full-body" }, { day: 0, block: "legs" } ] },
      session, session.merge(key: "legs", name: "Pierna", exercises: [ { exercise: "Sentadilla" } ]) ]
  end
  let(:nutrition) do
    { templates: [ { key: "day", kind: "nutrition_day", name: "Día",
                     recipes: [ { recipe: "Avena", servings: 1.5, meal_type: "breakfast", time: "08:00" } ] } ] }
  end

  def load_templates(list = templates, sport: "strength")
    described_class.call(dir: write_content("strength.yml" => { sport: sport, templates: list }, "nutrition.yml" => nutrition))
  end

  def template(key)
    Block.global.find_by!(catalog_key: key)
  end

  # `templates` with the entry `key` changed.
  def with(key, **changes)
    templates.map { |entry| entry[:key] == key ? entry.merge(changes) : entry }
  end

  def dump
    [ Block, BlockExercise, BlockRecipe, BlockSlot ].map { |model| model.order(:id).map(&:attributes) }
  end

  def refuse(list, *fragments)
    before = dump
    expect { load_templates(list) }.to raise_error(Catalog::InvalidContent) { |error|
      [ "strength.yml", *fragments ].each { |fragment| expect(error.message).to include(fragment) }
    }
    expect(dump).to eq(before)
  end

  it "creates published global blocks, children resolved whatever their order" do
    expect(load_templates).to have_attributes(created: 5, updated: 0, unchanged: 0)

    expect(template("full-body")).to have_attributes(
      organization_id: nil, created_by_id: nil, kind: "training_session", name: "Full body", sport: "strength",
      description: "Todo el cuerpo", session_type: "strength", tags: %w[fuerza], status: "published", version: 1,
      source: "manual"
    )
    expect(template("full-body").block_exercises.map { |r| [ r.exercise, r.position, r.sets, r.reps, r.metrics ] })
      .to eq([ [ squat, 0, 3, "10", { "rpe" => 7 } ], [ row, 1, 3, nil, {} ] ])
    expect(template("week").slots.map { |slot| [ slot.day_offset, slot.position, slot.child_block.catalog_key ] })
      .to eq([ [ 0, 0, "full-body" ], [ 0, 1, "legs" ], [ 2, 0, "full-body" ] ])
    expect(template("month").slots.map(&:child_block)).to all(eq(template("week")))
  end

  it "creates a nutrition day without sport" do
    load_templates

    expect(template("day").sport).to be_nil
    expect(template("day").block_recipes.sole).to have_attributes(recipe: oats, servings: 1.5, meal_type: "breakfast", time: "08:00")
  end

  it "lets a template override the file's sport and status" do
    load_templates(templates + [ session.merge(key: "general", sport: "general", status: "draft") ])

    expect(template("general")).to have_attributes(sport: "general", status: "draft")
  end

  it "does not write anything when nothing changed" do
    load_templates

    expect { expect(load_templates).to have_attributes(created: 0, updated: 0, unchanged: 5) }.not_to(change { dump })
  end

  it "updates only the template that changed, in place, with a new version" do
    load_templates
    others = Block.where.not(catalog_key: "full-body").order(:id).map(&:attributes)
    id = template("full-body").id

    report = load_templates(with("full-body", name: "Cuerpo entero", exercises: [ { exercise: "Remo", sets: 5 } ]))

    expect(report).to have_attributes(created: 0, updated: 1, unchanged: 4)
    expect(template("full-body")).to have_attributes(id: id, name: "Cuerpo entero", version: 2)
    expect(template("full-body").block_exercises.map { |r| [ r.exercise, r.sets ] }).to eq([ [ row, 5 ] ])
    expect(Block.where.not(catalog_key: "full-body").order(:id).map(&:attributes)).to eq(others)
  end

  it "notices a change in any part of a template" do
    load_templates
    day = nutrition[:templates].first

    { "full-body" => { exercises: [ { exercise: "Sentadilla", sets: 3, reps: "10", metrics: { rpe: 8 } }, { exercise: "Remo", sets: 3 } ] },
      "legs" => { tags: [] }, "week" => { slots: [ { day: 1, block: "full-body" } ] } }.each do |key, changes|
      load_templates(with(key, **changes))
      expect(template(key).version).to eq(2), key
    end
    nutrition[:templates] = [ day.merge(recipes: [ day[:recipes].first.merge(servings: 2) ]) ]
    load_templates
    expect(template("day").version).to eq(2)
  end

  it "puts back what someone edited by hand" do
    load_templates
    template("full-body").update!(name: "Otro", tags: [])

    expect(load_templates).to have_attributes(updated: 1)
    expect(template("full-body")).to have_attributes(name: "Full body", tags: %w[fuerza], version: 2)
  end

  it "retires with status draft and never deletes what left the files" do
    load_templates
    load_templates([ session.merge(status: "draft") ])

    expect(template("full-body").status).to eq("draft")
    expect(Block.global.count).to eq(5)
  end

  it "keeps the copies of the organizations and what their plans point to" do
    load_templates
    organization = create(:organization)
    copy = Blocks::DuplicateBlock.call(template("full-body"), organization: organization, user: nil)

    load_templates(with("full-body", name: "Cuerpo entero"))

    expect(copy.reload).to have_attributes(name: "Full body", version: 1)
    expect(copy.copied_from_id).to eq(template("full-body").id)
  end

  it "only uses the global catalog, even a retired item, preferring the published one" do
    create(:exercise, name: "Ajeno", organization: create(:organization))
    retired = create(:exercise, :draft, name: "Retirado")
    create(:exercise, :draft, name: "Sentadilla")

    refuse(with("legs", exercises: [ { exercise: "Ajeno" } ]), "legs", "Ajeno")
    load_templates(with("legs", exercises: [ { exercise: "Retirado" }, { exercise: "Sentadilla" } ]))
    expect(template("legs").block_exercises.map(&:exercise)).to eq([ retired, squat ])
  end

  it "fails naming the file and the key, saving nothing" do
    load_templates

    refuse(with("legs", exercises: [ { exercise: "Nada" } ]), "legs", "Nada")
    refuse(with("legs", kind: "nutrition_day", exercises: [], recipes: [ { recipe: "Nada" } ]), "legs", "Nada")
    refuse(with("week", slots: [ { day: 0, block: "nope" } ]), "week", "nope")
    refuse(with("week", slots: [ { block: "legs" } ]), "week", "day")
    refuse(with("week", slots: [ { day: 9, block: "legs" } ]), "week")
    refuse(with("month", slots: [ { day: 3, block: "week" } ]), "month")
    refuse(with("month", slots: [ { day: 0, block: "legs" } ]), "month")
    refuse(with("legs", exercises: [ { exercise: "Remo", metrics: { rounds: 3 } } ]), "legs", "rounds")
    refuse(with("legs", exercises: [ { exercise: "Remo", series: 3 } ]), "legs", "series")
    refuse(with("legs", exercises: "Remo"), "legs", "exercises")
    refuse(with("legs", exercises: []), "legs", "no exercises")
    refuse(with("legs", session_type: "long_run"), "legs")
    refuse(with("legs", name: nil), "legs")
    refuse(with("legs", kind: "training_week"), "legs")
  end

  it "refuses cycles, trees too deep and published templates with a draft inside" do
    refuse(with("month", slots: [ { day: 0, block: "month" } ]), "month", "itself")
    refuse(with("month", slots: [ { day: 0, block: "loop" } ]) +
           [ { key: "loop", kind: "training_program", name: "Bucle", slots: [ { day: 0, block: "month" } ] } ], "contain each other")
    nested = %w[p1 p2].map.with_index do |key, index|
      { key: key, kind: "training_program", name: key, slots: [ { day: 0, block: index.zero? ? "month" : "p1" } ] }
    end
    refuse(templates + nested, "p2", "levels")
    refuse(with("legs", status: "draft"), "week", "draft legs")
  end

  it "works without files" do
    expect(described_class.call(dir: content_dir)).to have_attributes(created: 0, updated: 0, unchanged: 0)
  end
end
