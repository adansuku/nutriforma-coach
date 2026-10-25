# frozen_string_literal: true

module Rules
  # Compares the weeks available for a Goal against the PROVISIONAL minimum
  # for its event_type (see PhaseDurations) and returns a clear result —
  # never a silent failure. A short deadline still gets its Goal and Phase
  # rows created (via PhaseAssigner, compressed); this only flags it.
  #
  # i18n: message is an i18n key, resolved at the presentation layer (keeps
  # this PORO language-agnostic, same convention as Rules::Adjustment).
  module ViabilityCheck
    Result = Data.define(:status, :message_key, :min_weeks_required, :weeks_available) do
      def ok? = status == "ok"
    end

    module_function

    def call(goal)
      min_weeks = PhaseDurations.for_event(goal.event_type)[:min_weeks]
      weeks_available = PhaseAssigner.weeks_until(goal.target_date)

      if weeks_available >= min_weeks
        Result.new(status: "ok", message_key: nil, min_weeks_required: min_weeks, weeks_available: weeks_available)
      else
        Result.new(
          status: "warning",
          message_key: "goals.viability.insufficient_time",
          min_weeks_required: min_weeks,
          weeks_available: weeks_available
        )
      end
    end
  end
end
