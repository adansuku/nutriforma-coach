# frozen_string_literal: true

module Ai
  module Validators
    # The structure of an AI block plan (NUTRI-056), from the kind's root
    # down: the program's weeks (`program`, exactly the brief's weeks), a
    # week's slots, the sessions/days the slots reach and their rows
    # (BlockRows). Roots: the first session (training_session), day
    # (nutrition_day) or week (training_week, nutrition_week), or the program.
    # Structural failures raise Ai::InvalidOutputError (see BlockPlan); rows
    # breaking a hard rule, and rows beyond ROWS_RANGE (`too_many_rows`), are
    # added to `rejected`. Pure Ruby.
    class BlockTree
      LEAF_ROOT_KINDS = %w[training_session nutrition_day].freeze

      attr_reader :root, :sessions, :days, :weeks, :program

      def initialize(facts, data, rows, rejected)
        @facts = facts
        @data = data
        @rows = rows
        @rejected = rejected
        @training = facts.training?
        @weeks = {}
        @program = []
      end

      def call
        @leaves_raw = index(@training ? "sessions" : "days")
        @weeks_raw = index("weeks")
        leaf_refs = build_root
        leaves = leaf_refs.to_h { |ref| [ ref, leaf(ref) ] }
        @sessions, @days = @training ? [ leaves, {} ] : [ {}, leaves ]
        self
      end

      private

      # The root's ref and the leaves it reaches.
      def build_root
        if LEAF_ROOT_KINDS.include?(@facts.kind)
          @root = @leaves_raw.keys.first || fail!("no root")
          return [ @root ]
        end

        if @facts.program?
          @program = program_refs
          @root = :program
        else
          @root = @weeks_raw.keys.first || fail!("no week")
        end
        (@program.presence || [ @root ]).uniq.each { |ref| @weeks[ref] = week(ref) }
        @weeks.values.flat_map { |week| week[:slots].map { |slot| slot[:ref] } }.uniq
      end

      # { ref => raw } of a list of the answer, checking its size and refs.
      def index(key)
        list = @data[key] || []
        fail!("#{key} is not a list") unless list.is_a?(Array)
        fail!("too many #{key}") if list.size > BlockPlan::LIMITS.fetch(key)

        list.each_with_object({}) do |entry, map|
          ref = BlockPlan.ref(entry.is_a?(Hash) ? entry["ref"] : nil)
          fail!("missing or repeated ref in #{key}") if ref.nil? || map.key?(ref)
          map[ref] = entry
        end
      end

      def program_refs
        refs = @data["program"]
        fail!("program is not a list") unless refs.is_a?(Array)
        refs = refs.map { |ref| BlockPlan.ref(ref) }
        fail!("program length differs from the brief's weeks") unless refs.size == @facts.weeks
        fail!("unknown week ref in program") unless refs.all? { |ref| @weeks_raw.key?(ref) }
        refs
      end

      def week(ref)
        raw = @weeks_raw.fetch(ref)
        slots = raw["slots"]
        fail!("a week without slots") unless slots.is_a?(Array) && slots.any?

        slots = slots.map { |slot| slot(slot) }
        days = slots.map { |slot| slot[:day_offset] }
        fail!("two days on one day of a nutrition week") if !@training && days.uniq.size != days.size
        { name: BlockPlan.name!(raw["name"], "week"), slots: slots }
      end

      def slot(slot)
        fail!("invalid slot") unless slot.is_a?(Hash)
        day = slot["day_offset"]
        fail!("day_offset outside 0-6") unless Validators.integer_in?(day, 0..6)
        ref = BlockPlan.ref(slot["ref"])
        fail!("unknown ref in a week") unless @leaves_raw.key?(ref)
        { day_offset: day, ref: ref }
      end

      def leaf(ref)
        raw = @leaves_raw.fetch(ref)
        name = BlockPlan.name!(raw["name"], @training ? "session" : "day")
        rows = raw[@training ? "exercises" : "meals"]
        fail!("rows are not a list") unless rows.is_a?(Array)

        kept = rows.each_with_index.filter_map { |row, index| keep(name, row.is_a?(Hash) ? row : {}, index) }
        fail!("a session or day left without rows") if kept.empty?
        leaf = { name: name, rows: kept }
        @training ? leaf.merge(session_type: session_type(raw["session_type"])) : leaf
      end

      def keep(container, row, index)
        result = @training ? @rows.exercise(row) : @rows.meal(row)
        reasons = result[:reasons] || []
        reasons += [ "too_many_rows" ] if index >= BlockPlan::ROWS_RANGE.max
        return result if reasons.empty?

        @rejected << { "index" => @rejected.size, "name" => "#{container} · #{result[:name]}", "reasons" => reasons.uniq }
        nil
      end

      def session_type(value)
        value if @facts.session_types.include?(value)
      end

      def fail!(message)
        BlockPlan.fail!(message)
      end
    end
  end
end
