# frozen_string_literal: true

module Rules
  # The outcome a rule produces. `delta_kcal_pct` and `delta_volume_pct` are
  # fractions (e.g. -0.075). `rule` is the rule code (R1…R11) for traceability.
  # `notes_key` is an i18n key resolved at the presentation layer (keeps the
  # engine language-agnostic). `excluded_muscle_groups` (R11, safety) lists
  # `Exercise#muscle_group` values to exclude from the training plan; empty
  # for every other rule. Data.define has no default kwargs, so every rule
  # must pass it explicitly (see CheckinRules::Base for the shared default).
  Adjustment = Data.define(:rule, :delta_kcal_pct, :delta_volume_pct, :notes_key, :excluded_muscle_groups) do
    def self.none
      new(rule: nil, delta_kcal_pct: 0.0, delta_volume_pct: 0.0, notes_key: nil, excluded_muscle_groups: [])
    end

    def applied?
      !rule.nil?
    end
  end
end
