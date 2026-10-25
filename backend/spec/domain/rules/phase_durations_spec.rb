# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::PhaseDurations do
  describe ".for_event" do
    it "returns the catalogued split for a known event_type" do
      result = described_class.for_event("10k")
      expect(result[:min_weeks]).to eq(10)
      expect(result[:base_pct] + result[:build_pct] + result[:peak_pct] + result[:taper_pct]).to eq(1.0)
    end

    it "is case-insensitive and trims whitespace" do
      expect(described_class.for_event("  10K  ")).to eq(described_class.for_event("10k"))
    end

    it "gives marathon a longer minimum than 5k" do
      expect(described_class.for_event("marathon")[:min_weeks]).to be > described_class.for_event("5k")[:min_weeks]
    end

    it "falls back to a generic split for an uncatalogued event_type" do
      expect(described_class.for_event("hyrox")).to eq(described_class::FALLBACK)
    end

    it "falls back for nil" do
      expect(described_class.for_event(nil)).to eq(described_class::FALLBACK)
    end
  end
end
