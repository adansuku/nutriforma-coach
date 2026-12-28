# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: the global exercises of db/catalog/exercises.
RSpec.describe Catalog::ExerciseLoader do
  let(:smash) do
    { name: "Pádel: remate", type: "technique", muscle_group: "shoulders", equipment: nil, level: "beginner",
      metrics: %w[sets reps], instructions: "Arma la pala.\nGolpea arriba." }
  end

  def load_exercises(*exercises, sport: "padel", **options)
    described_class.call(dir: write_content("padel.yml" => { sport: sport, exercises: exercises }), **options)
  end

  def refuse(exercise, *fragments, **options)
    expect { load_exercises(smash, exercise, **options) }.to raise_error(Catalog::InvalidContent) { |error|
      [ "padel.yml", *fragments ].each { |fragment| expect(error.message).to include(fragment) }
    }
    expect(Exercise.count).to eq(0)
  end

  it "creates published global exercises with a photo that are not engine candidates" do
    expect(load_exercises(smash)).to eq(1)

    expect(Exercise.sole).to have_attributes(
      name: "Pádel: remate", type: "technique", muscle_group: "shoulders", equipment: nil, level: "beginner",
      sport: "padel", metrics: %w[sets reps], instructions: "Arma la pala.\nGolpea arriba.", organization_id: nil,
      status: "published", engine_candidate: false, image_origin: "stock", image_url: CatalogImagePool.url(:ex_strength)
    )
  end

  it "changes nothing when loaded again" do
    load_exercises(smash)

    expect { load_exercises(smash) }.not_to(change { Exercise.all.map(&:attributes) })
  end

  it "updates the attributes but keeps what staff decided: status, engine candidate and steps" do
    load_exercises(smash)
    Exercise.sole.update!(status: "draft", engine_candidate: true, instructions: "Mi versión")

    load_exercises(smash.merge(level: "advanced", instructions: "Otra"))

    expect(Exercise.sole).to have_attributes(level: "advanced", status: "draft", engine_candidate: true,
                                             instructions: "Mi versión")
  end

  it "never touches a private exercise with the same name nor deletes what left the files" do
    own = create(:exercise, name: smash[:name], organization: create(:organization), level: "advanced")
    load_exercises(smash)
    load_exercises(smash.merge(name: "Pádel: globo"))

    expect(own.reload).to have_attributes(level: "advanced", sport: "strength")
    expect(Exercise.global.pluck(:name)).to contain_exactly("Pádel: remate", "Pádel: globo")
  end

  it "saves nothing when any exercise is not valid, naming it" do
    bad = smash.merge(name: "Pádel: mal")

    refuse(bad.merge(metrics: %w[power_watts]), "Pádel: mal", "power_watts")
    refuse(bad.merge(metrics: []), "Pádel: mal", "metric")
    refuse(bad.merge(type: "power"), "Pádel: mal", "type")
    refuse(bad.merge(muscle_group: "wrist"), "Pádel: mal", "muscle_group")
    refuse(bad.merge(equipment: "pala"), "Pádel: mal", "equipment")
    refuse(bad.merge(level: "pro"), "Pádel: mal")
    refuse(bad.except(:instructions), "Pádel: mal", "instructions")
    refuse(bad, "Pádel: remate", "sport", sport: nil)
    refuse(bad, "Pádel: remate", sport: "quidditch")
  end

  it "refuses a name of the base catalog" do
    refuse(smash.merge(name: "Plancha"), "Plancha", "base catalog", reserved_names: [ "Plancha" ])
  end
end
