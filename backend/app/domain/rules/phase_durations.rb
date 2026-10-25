# frozen_string_literal: true

module Rules
  # PROVISIONAL — minimum weeks and base/build/peak/taper split by Goal#event_type.
  # No validated per-sport periodization table exists yet (see
  # docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md, benchmark
  # Runna minimums, and docs/05-reglas/motor-reglas.md §5). Pending validation by
  # the domain expert — do not treat as authoritative.
  #
  # Fail-open by design: an uncatalogued event_type (new sport, free text) falls
  # back to a generic split rather than raising, since Goal#event_type has no
  # enum yet and we design for multi-sport extensibility from the start (product
  # decision §6.3) — new sports are new rows here, not new code.
  module PhaseDurations
    EVENT_TYPES = {
      "5k" => { min_weeks: 8, base_pct: 0.40, build_pct: 0.35, peak_pct: 0.15, taper_pct: 0.10 },
      "10k" => { min_weeks: 10, base_pct: 0.40, build_pct: 0.35, peak_pct: 0.15, taper_pct: 0.10 },
      "half_marathon" => { min_weeks: 12, base_pct: 0.40, build_pct: 0.35, peak_pct: 0.15, taper_pct: 0.10 },
      "marathon" => { min_weeks: 16, base_pct: 0.35, build_pct: 0.35, peak_pct: 0.15, taper_pct: 0.15 }
    }.freeze

    FALLBACK = { min_weeks: 8, base_pct: 0.40, build_pct: 0.35, peak_pct: 0.15, taper_pct: 0.10 }.freeze

    module_function

    # Duration/split config for a given event_type (fallback if uncatalogued).
    def for_event(event_type)
      EVENT_TYPES[normalize(event_type)] || FALLBACK
    end

    def normalize(event_type)
      event_type.to_s.strip.downcase
    end
  end
end
