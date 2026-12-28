# frozen_string_literal: true

module Rules
  # Result of MacroCalculator: calorie target split into macros (grams).
  MacroTargets = Data.define(:kcal, :protein_g, :carbs_g, :fat_g)
end
