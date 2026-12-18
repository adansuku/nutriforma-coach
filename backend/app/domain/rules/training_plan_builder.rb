# frozen_string_literal: true

module Rules
  # Builds a weekly training plan skeleton from the athlete's availability
  # (days_per_week, session_minutes, sport, level, equipment). Applies the 80/20
  # intensity split for runners and strength templates by level. Pure Ruby:
  # receives candidate exercises as plain data, returns a plan structure.
  # See motor-reglas.md §4.
  #
  # An `exercise` candidate responds to: id, type, sport, level, equipment,
  # muscle_group.
  PlannedExercise = Data.define(:exercise_id, :sets, :reps, :rpe, :rest_seconds, :position)
  PlannedSession  = Data.define(:day, :type, :duration_minutes, :exercises)
  TrainingPlanDraft = Data.define(:sessions)

  class TrainingPlanBuilder
    MAX_STRENGTH_EXERCISES = 5

    # `volume_delta_pct` scales strength sets within the level's template
    # range (e.g. -0.25 moves toward the template's minimum, for a deload
    # week from a weekly check-in adjustment — see NUTRI-021).
    def initialize(athlete, exercises, excluded_muscle_groups: [], volume_delta_pct: 0.0, config: Config.default)
      @athlete = athlete
      @exercises = exercises
      @excluded_muscle_groups = excluded_muscle_groups
      @volume_delta_pct = volume_delta_pct
      @cfg = config.section("training")
    end

    def call
      TrainingPlanDraft.new(sessions: build_sessions)
    end

    private

    def build_sessions
      @strength_sessions = 0
      session_types.each_with_index.map do |type, index|
        PlannedSession.new(
          day: index + 1,
          type:,
          duration_minutes: @athlete.session_minutes,
          exercises: type == "strength" ? strength_block(next_strength_index) : []
        )
      end
    end

    # Distribute the weekly days across session types. Runners follow the 80/20
    # split: most easy runs, ~1 quality per 3-4, plus strength for runners.
    def session_types
      days = @athlete.days_per_week.to_i.clamp(1, 7)
      if runner?
        quality = [ (days * (1 - @cfg["polarized_easy_ratio"])).round, 1 ].max
        strength = [ @cfg["strength_sessions_for_runners"], days - quality - 1 ].min.clamp(0, days)
        easy = days - quality - strength
        ([ "run" ] * easy) + ([ "run_quality" ] * quality) + ([ "strength" ] * strength)
      else
        [ "strength" ] * days
      end
    end

    def runner?
      %w[trail road].include?(@athlete.sport)
    end

    def next_strength_index
      @strength_sessions.tap { @strength_sessions += 1 }
    end

    # A strength session: pick published strength exercises for the athlete's
    # level/equipment, prescribe sets/rpe from the level template.
    def strength_block(session_index)
      tmpl = @cfg["strength_by_level"][@athlete.level] || @cfg["strength_by_level"]["beginner"]
      sets = scaled_sets(tmpl["sets"])
      rpe = tmpl["rpe"].last

      candidate_exercises(session_index).each_with_index.map do |ex, i|
        PlannedExercise.new(exercise_id: ex.id, sets:, reps: "8-10", rpe:,
                            rest_seconds: 90, position: i + 1)
      end
    end

    # Scales the template's max sets by the adjustment delta, clamped to the
    # template's own [min, max] range so a check-in adjustment can never push
    # volume outside what the level template allows.
    def scaled_sets(range)
      min, max = range.first, range.last
      scaled = (max * (1 + @volume_delta_pct)).round
      scaled.clamp(min, max)
    end

    # NUTRI-027: interleaves the muscle groups (one variant of each, then the
    # next variants) and rotates the variants of every group per strength
    # session, so the week's sessions don't repeat each other while each one
    # still covers as many groups as possible. The groups rotate too: there are
    # more groups than exercises per session, so a fixed order would leave the
    # last one untrained all week.
    def candidate_exercises(session_index)
      groups = @exercises.select { |e| e.type == "strength" && suitable?(e) }
                         .sort_by { |e| [ e.muscle_group.to_s, e.id.to_s ] }
                         .group_by(&:muscle_group).values
                         .map { |variants| variants.rotate(session_index) }
                         .rotate(session_index)
      depth = groups.map(&:size).max.to_i
      (0...depth).flat_map { |k| groups.filter_map { |variants| variants[k] } }.first(MAX_STRENGTH_EXERCISES)
    end

    def suitable?(exercise)
      (exercise.level.nil? || exercise.level == @athlete.level) &&
        (exercise.equipment.nil? || exercise.equipment == @athlete.equipment) &&
        !@excluded_muscle_groups.include?(exercise.muscle_group)
    end
  end
end
