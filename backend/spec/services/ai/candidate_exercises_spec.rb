# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::CandidateExercises do
  let(:organization) { create(:organization) }
  let!(:squat) { create(:exercise, name: "Sentadilla", sport: "trail", muscle_group: "legs", equipment: "gym") }
  let!(:plank) { create(:exercise, name: "Plancha", sport: "trail", muscle_group: "core", equipment: "home") }
  let!(:generic) { create(:exercise, name: "Estiramiento", sport: nil, muscle_group: nil, equipment: nil) }
  let!(:own) { create(:exercise, :private_item, organization: organization, name: "Propio", sport: "trail", muscle_group: "Back") }

  before do
    create(:exercise, name: "Boxeo", sport: "boxing", muscle_group: "arms")
    create(:exercise, :draft, name: "Borrador global", sport: "trail")
    create(:exercise, :private_item, :draft, organization: organization, name: "Borrador propio", sport: "trail")
    create(:exercise, :private_item, name: "De otra organización", sport: "trail")
  end

  def candidates(**brief)
    described_class.for(organization: organization, brief: Ai::Brief.new({ kind: "training_session", sport: "trail" }.merge(brief)))
  end

  it "is the organization's published library of the brief's sport or none, by name" do
    expect(candidates).to eq([ generic, plank, own, squat ])
  end

  # NUTRI-115
  it "adds the strength exercises to a gym brief, not the other way round" do
    press = create(:exercise, name: "Press", sport: "strength")
    cable = create(:exercise, :private_item, organization: organization, name: "Polea", sport: "gym")

    expect(candidates(sport: "gym")).to eq([ generic, cable, press ])
    expect(candidates(sport: "strength")).to eq([ generic, press ])
  end

  it "drops the muscle groups the injury areas exclude (R11), whatever their case" do
    expect(candidates(injury_areas: %w[rodilla])).to eq([ generic, plank, own ])
    expect(candidates(injury_areas: %w[lumbar])).to eq([ generic, squat ])
  end

  it "drops gym exercises for a home brief" do
    expect(candidates(equipment: "home")).to eq([ generic, plank ])
  end

  it "caps the list" do
    stub_const("#{described_class}::LIMIT", 2)

    expect(candidates).to eq([ generic, plank ])
  end
end
