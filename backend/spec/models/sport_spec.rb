# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sport, type: :model do
  subject(:sport) { described_class.new(key: "fencing", session_types: %w[technique], metrics: %w[rounds]) }

  it "is valid with a snake_case key and known vocabularies" do
    expect(sport).to be_valid
  end

  it "requires a unique key" do
    sport.key = "boxing"
    expect(sport).not_to be_valid
    expect(sport.errors[:key]).to be_present
  end

  it "rejects a key that is not snake_case" do
    sport.key = "Box Ing"
    expect(sport).not_to be_valid
  end

  it "rejects session types outside SESSION_TYPES" do
    sport.session_types = %w[technique duel]
    expect(sport).not_to be_valid
    expect(sport.errors[:session_types].join).to include("duel")
  end

  it "rejects metrics outside METRICS" do
    sport.metrics = %w[rounds punches]
    expect(sport).not_to be_valid
    expect(sport.errors[:metrics].join).to include("punches")
  end

  describe ".keys" do
    it "lists active keys only" do
      described_class.find_by!(key: "padel").update!(active: false)

      expect(described_class.keys).to include("trail", "road", "strength", "boxing", "general")
      expect(described_class.keys).not_to include("padel")
    end
  end

  describe ".ordered" do
    it "orders by position" do
      expect(described_class.active.ordered.pluck(:key).first(4)).to eq(%w[trail road strength boxing])
    end
  end

  describe ".engine_supported?" do
    it "is true only for trail, road and strength" do
      expect(described_class.engine_supported_keys).to contain_exactly("trail", "road", "strength")
      expect(described_class.engine_supported?("road")).to be true
      expect(described_class.engine_supported?("boxing")).to be false
      expect(described_class.engine_supported?("unknown")).to be false
    end
  end

  describe "#name" do
    it "comes from i18n in the default locale (es)" do
      expect(described_class.find_by!(key: "road").name).to eq("Running")
      expect(described_class.find_by!(key: "swimming").name).to eq("Natación")
    end

    it "falls back to the humanized key when untranslated" do
      expect(sport.name).to eq("Fencing")
    end
  end

  # NUTRI-046: vocabularies a block (or exercise) may use for its sport.
  describe ".metrics_for / .session_types_for" do
    it "returns the sport's own vocabulary" do
      expect(described_class.metrics_for("boxing")).to eq(described_class.find_by!(key: "boxing").metrics)
      expect(described_class.session_types_for("strength")).to eq(%w[strength mobility])
    end

    it "falls back to the closed vocabulary without a sport or with an unknown one" do
      expect(described_class.metrics_for(nil)).to eq(described_class::METRICS)
      expect(described_class.session_types_for("quidditch")).to eq(described_class::SESSION_TYPES)
    end
  end
end
