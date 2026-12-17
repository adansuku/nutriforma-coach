# frozen_string_literal: true

module Rules
  # What to actually do in an engine run session (NUTRI-107): warmup, main set
  # and cooldown plus the target intensity, from the session type, the
  # athlete's level, the goal phase and the minutes available. Every number is
  # PROVISIONAL and lives in config/rules_engine.yml → run_sessions. Pure Ruby,
  # plain data out (wording belongs to the serializer). See motor-reglas.md §4.
  class RunSessionGuide
    TYPES = %w[run run_quality].freeze
    DEFAULT_LEVEL = "beginner"
    DEFAULT_PHASE = "default"

    # format: "continuous" | "tempo" | "intervals"; blocks: warmup, main, cooldown.
    Guide = Data.define(:kind, :format, :zone, :rpe_min, :rpe_max, :blocks)
    # reps/work/recovery only for intervals; easy_minutes is the part of a
    # quality main block left to easy running.
    Block = Data.define(:key, :minutes, :reps, :work_minutes, :recovery_minutes, :easy_minutes) do
      def initialize(key:, minutes:, reps: nil, work_minutes: nil, recovery_minutes: nil, easy_minutes: 0)
        super
      end
    end

    def initialize(type:, duration_minutes:, level: nil, phase_type: nil, config: Config.default)
      @type = type.to_s
      @duration = duration_minutes
      @level = level.to_s
      @phase = phase_type.nil? ? DEFAULT_PHASE : phase_type.to_s
      @cfg = config.section("run_sessions")
    end

    # Nil when there is nothing to guide: not a run, or too short / no duration.
    def call
      return unless TYPES.include?(@type) && @duration && @duration >= @cfg["min_duration_minutes"]

      warmup, main, cooldown = split_duration
      intensity = @cfg["intensity"][format]
      Guide.new(kind: @type == "run" ? "easy" : "quality", format:, zone: intensity["zone"],
                rpe_min: intensity["rpe"].first, rpe_max: intensity["rpe"].last,
                blocks: [ Block.new(key: "warmup", minutes: warmup), main_block(main),
                          Block.new(key: "cooldown", minutes: cooldown) ])
    end

    private

    def format
      return "continuous" if @type == "run"

      @cfg["quality_format_by_phase"].fetch(@phase) { @cfg["quality_format_by_phase"][DEFAULT_PHASE] }
    end

    def by_level(table)
      table.fetch(@level) { table[DEFAULT_LEVEL] }
    end

    # [warmup, main, cooldown], summing to the duration. Warmup and cooldown
    # shrink together when a short session cannot fit them.
    def split_duration
      warmup = easing_minutes(@cfg["warmup"])
      cooldown = easing_minutes(@cfg["cooldown"])
      limit = (@duration * @cfg["max_easing_share"]).floor
      if warmup + cooldown > limit
        warmup = (limit * warmup.fdiv(warmup + cooldown)).round
        cooldown = limit - warmup
      end
      [ warmup, @duration - warmup - cooldown, cooldown ]
    end

    def easing_minutes(rule)
      (@duration * rule["share"]).round.clamp(rule["min"], rule["max"])
    end

    def main_block(minutes)
      case format
      when "intervals" then IntervalSet.new(minutes, by_level(@cfg["intervals"]["by_level"]),
                                            @cfg["intervals"], taper: @phase == "taper").block
      when "tempo"
        cap = by_level(@cfg["tempo_max_minutes_by_level"])
        Block.new(key: "main", minutes:, easy_minutes: [ minutes - cap, 0 ].max)
      else Block.new(key: "main", minutes:)
      end
    end

    # Fits the level's repetitions (work + recovery) into the main block; the
    # minutes left over are easy running.
    class IntervalSet
      def initialize(minutes, level_rule, rules, taper:)
        @minutes = minutes
        @rule = level_rule
        @rules = rules
        @taper = taper
        # Too short for the level's repetitions: fall back to shorter ones.
        @rule = level_rule.merge(rules["short"]) if fitting(level_rule) < rules["min_reps"]
      end

      def block
        cycle = @rule["work"] + @rule["recovery"]
        Block.new(key: "main", minutes: @minutes, reps:, work_minutes: @rule["work"],
                  recovery_minutes: @rule["recovery"], easy_minutes: @minutes - (reps * cycle))
      end

      private

      def fitting(rule)
        @minutes / (rule["work"] + rule["recovery"])
      end

      def reps
        fitted = [ fitting(@rule), @rule["max_reps"] ].min
        return fitted unless @taper

        [ (fitted * @rules["taper_reps_factor"]).round, @rules["min_reps"] ].max.clamp(..fitted)
      end
    end
    private_constant :IntervalSet
  end
end
