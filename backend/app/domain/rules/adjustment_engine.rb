# frozen_string_literal: true

module Rules
  # Evaluates all check-in rules (R1–R11, all registered in RULES below)
  # against a context and picks the governing adjustment. Meta-rules
  # (docs/05-reglas/motor-reglas.md §3):
  #   - at most one calorie adjustment, capped at ±max_calorie_adjust_pct
  #   - priority order: safety (R11) > recovery > adherence > calories > comfort
  #   - during a Goal's taper phase (NUTRI-013), no rule may raise volume —
  #     "un taper no se arregla subiendo volumen" — enforced as a context-aware
  #     cap below, the same way the calorie cap works, since no single rule
  #     currently emits a positive delta_volume_pct to intercept directly.
  # Pure Ruby: no DB. Register/reorder rules here — adding a rule is one line.
  class AdjustmentEngine
    RULES = [
      CheckinRules::RuleR11, # new injury/discomfort (safety, top priority)
      CheckinRules::RuleR7,  # fatigue (recovery)
      CheckinRules::RuleR8,  # deload (recovery)
      CheckinRules::RuleR2,  # low adherence
      CheckinRules::RuleR9,  # plan doesn't fit
      CheckinRules::RuleR6,  # diet break
      CheckinRules::RuleR1,  # stalled deficit
      CheckinRules::RuleR3,  # losing too fast
      CheckinRules::RuleR4,  # surplus control
      CheckinRules::RuleR5,  # high hunger
      CheckinRules::RuleR10  # digestion
    ].freeze

    def initialize(context, config: Config.default)
      @ctx = context
      @config = config
    end

    # Returns the list of matching adjustments, ordered by priority (most
    # important first). The first element is the governing one.
    def evaluate
      matches = RULES
        .map { |klass| klass.new(@ctx, config: @config) }
        .select(&:applies?)
        .sort_by { |rule| rule.class.priority }
        .map(&:adjustment)

      matches.map { |adj| cap(adj) }
    end

    # The single governing adjustment (highest priority), or a no-op.
    def call
      evaluate.first || Adjustment.none
    end

    private

    # Clamp the calorie delta to the configured maximum magnitude, and clamp
    # volume to never increase while the profile is in a taper phase.
    def cap(adjustment)
      adjustment = cap_calorie(adjustment)
      cap_taper_volume(adjustment)
    end

    def cap_calorie(adjustment)
      max = @config.get("checkin", "max_calorie_adjust_pct")
      capped = adjustment.delta_kcal_pct.clamp(-max, max)
      return adjustment if capped == adjustment.delta_kcal_pct

      adjustment.with(delta_kcal_pct: capped)
    end

    def cap_taper_volume(adjustment)
      return adjustment unless @ctx.current_phase == "taper"
      return adjustment if adjustment.delta_volume_pct <= 0

      adjustment.with(delta_volume_pct: 0.0, notes_key: "rules.adjustments.taper_volume_capped")
    end
  end
end
