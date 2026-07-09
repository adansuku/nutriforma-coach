# frozen_string_literal: true

module Rules
  # Splits a calorie target into protein / fat / carbs (in that order), reading
  # tunable g/kg bands from config. Pure Ruby. See motor-reglas.md §2.
  MacroTargets = Data.define(:kcal, :protein_g, :carbs_g, :fat_g)

  class MacroCalculator
    KCAL_PER_G = { protein: 4, carbs: 4, fat: 9 }.freeze

    def initialize(athlete, calorie_target, config: Config.default)
      @athlete = athlete
      @kcal = calorie_target
      @config = config
    end

    def call
      protein_g = (protein_per_kg * @athlete.weight).round
      fat_g = fat_grams.round
      carbs_kcal = @kcal - (protein_g * KCAL_PER_G[:protein]) - (fat_g * KCAL_PER_G[:fat])
      carbs_g = [ carbs_kcal, 0 ].max / KCAL_PER_G[:carbs]

      MacroTargets.new(kcal: @kcal, protein_g:, carbs_g: carbs_g.round, fat_g:)
    end

    private

    def protein_per_kg
      table = @config.section("protein_g_per_kg")
      key = case @athlete.goal
      when "lose_fat" then "lose_fat"
      when "strength" then "strength"
      when "performance" then "endurance"
      else "default"
      end
      table[key] || table["default"]
    end

    def fat_grams
      pct = @config.get("fat", "pct_of_calories")
      by_pct = (@kcal * pct) / KCAL_PER_G[:fat]
      floor = @config.get("fat", "min_g_per_kg") * @athlete.weight
      [ by_pct, floor ].max
    end
  end
end
