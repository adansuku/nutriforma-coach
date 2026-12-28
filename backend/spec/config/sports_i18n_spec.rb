# frozen_string_literal: true

require "rails_helper"

# Every sport key and vocabulary entry needs a translated label in every
# available locale (NUTRI-049): names are never stored in the database.
RSpec.describe "sports i18n" do
  sport_keys = YAML.safe_load_file(Rails.root.join("config/sports.yml")).map { |s| s.fetch("key") }

  %i[es en].each do |locale|
    context "in #{locale}" do
      it "translates every sport name in config/sports.yml" do
        missing = sport_keys.reject { |key| I18n.exists?("sports.names.#{key}", locale) }
        expect(missing).to be_empty
      end

      it "translates every session type" do
        missing = Sport::SESSION_TYPES.reject { |key| I18n.exists?("sports.session_types.#{key}", locale) }
        expect(missing).to be_empty
      end

      it "translates every metric" do
        missing = Sport::METRICS.reject { |key| I18n.exists?("sports.metrics.#{key}", locale) }
        expect(missing).to be_empty
      end

      it "translates the unsupported-sport error and the unknown-values validation" do
        expect(I18n.exists?("training_plans.unsupported_sport", locale)).to be true
        expect(I18n.exists?("activerecord.errors.messages.unknown_values", locale)).to be true
      end
    end
  end

  it "only uses known vocabularies in config/sports.yml" do
    YAML.safe_load_file(Rails.root.join("config/sports.yml")).each do |sport|
      expect(sport.fetch("session_types") - Sport::SESSION_TYPES).to be_empty, sport["key"]
      expect(sport.fetch("metrics") - Sport::METRICS).to be_empty, sport["key"]
    end
  end
end
