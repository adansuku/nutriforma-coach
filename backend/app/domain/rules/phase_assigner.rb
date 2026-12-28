# frozen_string_literal: true

module Rules
  # Calculates the base/build/peak/taper phases for a Goal, working backward
  # from target_date (docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md
  # — plan backward from the event date, Runna-style). Pure Ruby: returns plain
  # attribute hashes, never touches the database — Services::AssignPhases
  # persists them. Splits are PROVISIONAL (see PhaseDurations).
  #
  # When there isn't enough time for the catalogued split, the phases are
  # compressed proportionally rather than extended past today — the Goal is
  # never silently given an unrealistic multi-month plan it doesn't have time
  # for (see ViabilityCheck for the companion warning).
  module PhaseAssigner
    PHASE_ORDER = %w[base build peak taper].freeze

    module_function

    # Returns an array of attribute hashes, one per phase, in chronological
    # order (base first, taper last ending on target_date).
    def call(goal)
      split = PhaseDurations.for_event(goal.event_type)
      weeks_available = weeks_until(goal.target_date)
      weeks_per_phase = allocate_weeks(weeks_available, split)

      build_phases(goal.target_date, weeks_per_phase)
    end

    def weeks_until(target_date)
      ((target_date - Date.current).to_f / 7).ceil.clamp(1, Float::INFINITY).to_i
    end

    # Distributes the available weeks across phases using the split
    # percentages. When the deadline is too short to give every phase at
    # least 1 week, compresses by dropping the earliest (lowest-priority)
    # phases first — base, then build, then peak — rather than letting the
    # total exceed what's actually available (the Goal is never given more
    # calendar than today..target_date allows).
    def allocate_weeks(weeks_available, split)
      phases = PHASE_ORDER.last(weeks_available.clamp(1, PHASE_ORDER.size))
      raw_split = phases.sum { |phase| split[:"#{phase}_pct"] }
      raw = phases.map { |phase| weeks_available * split[:"#{phase}_pct"] / raw_split }
      whole = raw.map { |w| w.floor.clamp(1, Float::INFINITY).to_i }

      # Hand any remaining weeks (from flooring) to the earliest phase kept.
      remainder = weeks_available - whole.sum
      whole[0] += remainder if remainder > 0

      phases.zip(whole).to_h
    end

    # Builds phases working backward from target_date so taper always ends
    # exactly on the goal date. weeks_per_phase may omit the earliest phases
    # when the deadline was too short to fit all 4 (see .allocate_weeks).
    def build_phases(target_date, weeks_per_phase)
      phases = []
      cursor = target_date

      weeks_per_phase.keys.reverse_each do |phase_type|
        weeks = weeks_per_phase[phase_type]
        ends_on = cursor
        starts_on = ends_on - (weeks * 7) + 1

        phases.unshift(phase_attributes(phase_type, starts_on, ends_on))
        cursor = starts_on - 1
      end

      # Whole weeks counted back from target_date land a few days around
      # today; the plan runs from today, so the athlete always has a phase.
      phases.first[:starts_on] = Date.current
      phases
    end

    def phase_attributes(phase_type, starts_on, ends_on)
      {
        phase_type: phase_type,
        starts_on: starts_on,
        ends_on: ends_on,
        volume_multiplier: volume_multiplier_for(phase_type),
        intensity_note: intensity_note_for(phase_type),
        carb_band: carb_band_for(phase_type)
      }
    end

    # PROVISIONAL per-phase training/nutrition notes — see
    # docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md §4.
    def volume_multiplier_for(phase_type)
      { "base" => 1.0, "build" => 1.1, "peak" => 1.0, "taper" => 0.5 }.fetch(phase_type)
    end

    def intensity_note_for(phase_type)
      {
        "base" => "aerobic base, low-moderate intensity",
        "build" => "progressive overload, increasing intensity",
        "peak" => "race-specific intensity, volume holds",
        "taper" => "reduced volume, intensity maintained"
      }.fetch(phase_type)
    end

    def carb_band_for(phase_type)
      { "base" => "moderate", "build" => "moderate", "peak" => "high", "taper" => "high" }.fetch(phase_type)
    end
  end
end
