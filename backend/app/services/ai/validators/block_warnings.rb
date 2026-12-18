# frozen_string_literal: true

module Ai
  module Validators
    # Soft rules of a validated training block plan (NUTRI-056): the plan is
    # saved all the same, and each warning ({ "code", "params" }, texts under
    # `ai.warnings`) is shown when the coach reviews it. Pure Ruby.
    #   sets_above_level        { session, exercise, sets, max }: sets above
    #                           the level's strength_by_level max
    #   days_per_week_mismatch  { week, count, expected }: training days (distinct
    #                           day_offsets) of a week ≠ the brief's days_per_week
    #   volume_jump             { week }: a program week's volume rises more
    #                           than weekly_volume_increase_max above the
    #                           highest previous week (a deload week, then back
    #                           to normal, is no jump)
    # Volume (PROVISIONAL): Σ over the week's slots of its session's rows of
    # sets + duration_seconds / 60 (one set ≈ one minute of work).
    class BlockWarnings
      def initialize(facts, sessions:, weeks:, program:)
        @facts = facts
        @sessions = sessions
        @weeks = weeks
        @program = program
      end

      def call
        return [] unless @facts.training?

        sets_above_level + days_per_week_mismatch + volume_jumps
      end

      private

      def sets_above_level
        return [] unless @facts.sets_max

        @sessions.values.flat_map do |session|
          session[:rows].select { |row| row[:attributes][:sets].to_i > @facts.sets_max }.map do |row|
            warning("sets_above_level", session: session[:name], exercise: row[:name],
                                        sets: row[:attributes][:sets], max: @facts.sets_max)
          end
        end.uniq
      end

      def days_per_week_mismatch
        return [] unless @facts.days_per_week

        @weeks.values.filter_map do |week|
          count = week[:slots].map { |slot| slot[:day_offset] }.uniq.size
          next if count == @facts.days_per_week

          warning("days_per_week_mismatch", week: week[:name], count: count, expected: @facts.days_per_week)
        end
      end

      def volume_jumps
        volumes = @program.map { |ref| week_volume(@weeks.fetch(ref)) }
        (1...volumes.size).filter_map do |index|
          peak = volumes.first(index).max
          next unless peak.positive? && volumes[index] > peak * (1 + @facts.volume_increase_max) + 1e-9

          warning("volume_jump", week: index + 1)
        end
      end

      def week_volume(week)
        week[:slots].sum { |slot| session_volume(@sessions.fetch(slot[:ref])) }
      end

      def session_volume(session)
        session[:rows].sum do |row|
          row[:attributes][:sets].to_i + (row[:attributes][:duration_seconds].to_i / 60.0)
        end
      end

      def warning(code, **params)
        { "code" => code, "params" => params.stringify_keys }
      end
    end
  end
end
