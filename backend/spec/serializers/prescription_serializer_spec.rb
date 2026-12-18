# frozen_string_literal: true

require "rails_helper"

RSpec.describe PrescriptionSerializer do
  def items(sport_metrics = nil, **attributes)
    described_class.new(sport_metrics).call(SessionExercise.new(attributes)).map { |i| i.values_at(:key, :label, :value) }
  end

  it "formats and translates the columns and the sport metrics" do
    expect(items(rounds: 3, duration_seconds: 90, distance_m: 400, intensity: "Z2", reps: "8", sets: 4,
                 metrics: { "weight_kg" => 22.5, "pace" => "4:30/km" }))
      .to eq([ [ "rounds", "Asaltos / rondas", "3" ], [ "duration_minutes", "Duración (min)", "1,5" ],
               [ "distance_m", "Distancia (m)", "400" ], [ "intensity", "Intensidad", "Z2" ],
               [ "weight_kg", "Peso (kg)", "22,5" ], [ "pace", "Ritmo", "4:30/km" ] ])
  end

  it "includes sets only without reps" do
    expect(items(sets: 4)).to eq([ [ "sets", "Series", "4" ] ])
    expect(items(sets: 4, reps: "8", rest_seconds: 60)).to eq([])
  end

  it "does not repeat the metrics a column already covers" do
    expect(items(rpe: 7, rounds: 2, metrics: { "rpe" => 9, "rounds" => 5, "sets" => 3, "rest_seconds" => 30 }))
      .to eq([ [ "rounds", "Asaltos / rondas", "2" ], [ "rpe", "RPE", "7" ] ])
    expect(items(metrics: { "rpe" => 9 })).to eq([ [ "rpe", "RPE", "9" ] ])
  end

  it "reads the duration in seconds for sports timed so, and under a minute" do
    expect(items(%w[work_seconds], duration_seconds: 180)).to eq([ [ "work_seconds", "Trabajo (s)", "180" ] ])
    expect(items(duration_seconds: 30)).to eq([ [ "work_seconds", "Trabajo (s)", "30" ] ])
  end

  it "skips values it cannot print" do
    expect(items(metrics: { "pace" => " ", "power_watts" => [ 1 ], "unknown" => 1 })).to eq([])
  end
end
