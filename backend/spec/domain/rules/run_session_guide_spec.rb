# frozen_string_literal: true

require "rails_helper"

# NUTRI-107: the values are PROVISIONAL (config/rules_engine.yml → run_sessions).
RSpec.describe Rules::RunSessionGuide do
  def guide(type: "run_quality", level: "intermediate", phase_type: nil, duration: 60)
    described_class.new(type:, level:, phase_type:, duration_minutes: duration).call
  end

  def minutes(result) = result.blocks.map(&:minutes)

  def main(result) = result.blocks[1]

  it "gives an easy run as continuous zone 2 at RPE 3-4" do
    result = guide(type: "run")

    expect(result).to have_attributes(kind: "easy", format: "continuous", zone: 2, rpe_min: 3, rpe_max: 4)
    expect(result.blocks.map(&:key)).to eq(%w[warmup main cooldown])
    expect(main(result)).to have_attributes(minutes: 40, reps: nil, easy_minutes: 0)
  end

  it "keeps an easy run the same in every phase" do
    expect(guide(type: "run", phase_type: "peak")).to eq(guide(type: "run"))
  end

  it "gives a quality run in base phase as a zone 3 tempo at RPE 5-6" do
    result = guide(phase_type: "base")

    expect(result).to have_attributes(kind: "quality", format: "tempo", zone: 3, rpe_min: 5, rpe_max: 6)
    expect(main(result)).to have_attributes(minutes: 40, reps: nil, easy_minutes: 10)
  end

  [ "build", "peak", "taper", nil, "unknown" ].each do |phase|
    it "gives a quality run in phase #{phase.inspect} as zone 4 intervals at RPE 7-8" do
      expect(guide(phase_type: phase)).to have_attributes(format: "intervals", zone: 4, rpe_min: 7, rpe_max: 8)
    end
  end

  {
    "beginner" => [ 2, 2, 6, 16 ],
    "intermediate" => [ 4, 2, 5, 10 ],
    "advanced" => [ 5, 2, 5, 5 ]
  }.each do |level, (work, recovery, reps, easy)|
    it "fits #{level} intervals into a 60 minute session, capped by level" do
      expect(main(guide(level:))).to have_attributes(
        work_minutes: work, recovery_minutes: recovery, reps:, easy_minutes: easy
      )
    end
  end

  it "caps the advanced repetitions in a long session" do
    expect(main(guide(level: "advanced", duration: 90))).to have_attributes(reps: 6, easy_minutes: 28)
  end

  it "treats a missing or unknown level as beginner" do
    expect(guide(level: nil)).to eq(guide(level: "beginner"))
    expect(guide(level: "elite", phase_type: "base")).to eq(guide(level: "beginner", phase_type: "base"))
  end

  it "does fewer repetitions while tapering" do
    %w[beginner intermediate advanced].each do |level|
      expect(main(guide(level:, phase_type: "taper")).reps).to be < main(guide(level:, phase_type: "peak")).reps
    end
  end

  { 30 => [ 10, 15, 5 ], 45 => [ 10, 27, 8 ], 60 => [ 10, 40, 10 ], 90 => [ 10, 70, 10 ] }.each do |duration, split|
    it "splits #{duration} minutes into #{split.join('/')}" do
      expect(minutes(guide(duration:))).to eq(split)
    end
  end

  it "falls back to short repetitions when the level's do not fit" do
    expect(main(guide(level: "advanced", duration: 20))).to have_attributes(work_minutes: 1, recovery_minutes: 1, reps: 5)
  end

  it "keeps every block positive and summing to the duration, for any input" do
    levels = [ nil, "beginner", "intermediate", "advanced" ]
    phases = [ nil, "base", "build", "peak", "taper" ]

    [ "run", "run_quality" ].product(levels, phases, (10..180).to_a).each do |type, level, phase_type, duration|
      result = guide(type:, level:, phase_type:, duration:)
      block = main(result)

      expect(minutes(result).sum).to eq(duration)
      expect(minutes(result)).to all(be_positive)
      expect(block.easy_minutes).to be_between(0, block.minutes)
      next unless block.reps

      expect(block.reps).to be >= 2
      expect((block.reps * (block.work_minutes + block.recovery_minutes)) + block.easy_minutes).to eq(block.minutes)
    end
  end

  it "has no guide without a duration, when it is tiny, or for other session types" do
    expect(guide(duration: nil)).to be_nil
    expect(guide(duration: 9)).to be_nil
    expect(guide(duration: 0)).to be_nil
    expect(guide(type: "strength")).to be_nil
  end
end
