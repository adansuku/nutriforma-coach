# frozen_string_literal: true

require "rails_helper"

# Every closed vocabulary the backoffice displays needs a label in every
# available locale (NUTRI-071): the panel never shows the stored English key.
RSpec.describe "backoffice values i18n" do
  vocabularies = {
    goal: Profile::GOALS,
    level: Profile::LEVELS | Exercise::LEVELS,
    equipment: Profile::EQUIPMENTS,
    muscle_group: Exercise::MUSCLE_GROUPS,
    recipe_tag: Recipe::TAGS,
    food_source: Food::SOURCES
  }

  %i[es en].each do |locale|
    context "in #{locale}" do
      vocabularies.each do |kind, values|
        it "labels every #{kind}" do
          missing = values.reject { |value| I18n.exists?("backoffice.values.#{kind}.#{value}", locale) }
          expect(missing).to be_empty
        end
      end

      it "labels every subscription" do
        missing = User::SUBSCRIPTIONS.reject { |plan| I18n.exists?("backoffice.shared.subscription.#{plan}", locale) }
        expect(missing).to be_empty
      end
    end
  end
end
