# frozen_string_literal: true

module Calendar
  # Targets of a nutrition plan a coach operation creates (NUTRI-048):
  #   1. copied from the client's latest nutrition plan that has targets;
  #   2. else the engine's targets for the profile (the same calculators
  #      GenerateNutritionPlan uses, from scratch), when the profile has
  #      what they need;
  #   3. else none (nulls).
  # → { target_kcal:, protein:, carbs:, fat: } (values may be nil).
  class NutritionTargets
    KEYS = %i[target_kcal protein carbs fat].freeze
    REQUIRED_PROFILE = %i[weight height age sex goal].freeze

    def self.for(client)
      new(client).call
    end

    def initialize(client)
      @client = client
    end

    def call
      latest_plan_targets || engine_targets || KEYS.index_with { nil }
    end

    private

    def latest_plan_targets
      plan = @client.nutrition_plans.where.not(target_kcal: nil)
                    .order(Arel.sql("starts_on DESC NULLS LAST"), week: :desc, created_at: :desc).first
      plan&.slice(*KEYS)&.symbolize_keys
    end

    def engine_targets
      profile = @client.profile
      return nil if profile.nil? || REQUIRED_PROFILE.any? { |attribute| profile.public_send(attribute).blank? }

      athlete = BuildAthlete.new(profile).call
      macros = Rules::MacroCalculator.new(athlete, Rules::CalorieCalculator.new(athlete).target).call
      { target_kcal: macros.kcal, protein: macros.protein_g, carbs: macros.carbs_g, fat: macros.fat_g }
    end
  end
end
