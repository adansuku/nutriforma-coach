# frozen_string_literal: true

module Ai
  module Validators
    # Validates an AI block plan (NUTRI-056) against Validators::BlockFacts.
    # Pure Ruby, no database. The answer's shape (Prompts::BlockSchema): name,
    # description, new_exercises, new_recipes, sessions, days, weeks, program.
    # Only what the kind's root reaches is kept (BlockTree): unreferenced
    # sessions/days/weeks/new items are ignored.
    #
    #   - Rows breaking a hard rule (BlockRows, BlockNewItems) are dropped and
    #     listed in `rejected` ([{ "index", "name", "reasons" }], the name is
    #     "container · item").
    #   - A broken structure raises Ai::InvalidOutputError (→ failed
    #     invalid_output): no usable root, a session/day left without rows, a
    #     week without slots, a program whose length ≠ the brief's weeks,
    #     day_offset outside 0–6, two days on one nutrition-week day, unknown
    #     or duplicated refs, more than LIMITS, an invalid or red-line name
    #     or description.
    #   - Soft rules → `warnings` (BlockWarnings).
    class BlockPlan
      LIMITS = { "sessions" => 12, "days" => 7, "weeks" => 6 }.freeze
      ROWS_RANGE = (1..12)
      DESCRIPTION_MAX = 2000

      # sessions { ref => { name:, session_type:, rows: } }, days { ref => { name:, rows: } },
      # weeks { ref => { name:, slots: [{ day_offset:, ref: }] } }, program [week ref],
      # new_items { ref => Validators::Outcome }, root: the root's ref (:program for a program).
      Result = Data.define(:name, :description, :root, :new_items, :sessions, :days, :weeks, :program,
                           :rejected, :warnings)

      # A ref or a candidate id as the plan's rows use it: stripped, lowercase.
      def self.ref(value)
        value.is_a?(String) ? value.strip.downcase.presence : nil
      end

      def self.fail!(message)
        raise InvalidOutputError, message
      end

      def initialize(facts)
        @facts = facts
      end

      def call(data)
        self.class.fail!("the answer is not an object") unless data.is_a?(Hash)

        rejected = []
        new_items = BlockNewItems.new(@facts, rejected).call(data[@facts.training? ? "new_exercises" : "new_recipes"])
        tree = BlockTree.new(@facts, data, BlockRows.new(@facts, new_items), rejected).call
        Result.new(name: name(data["name"]), description: description(data["description"]), root: tree.root,
                   new_items: used_items(new_items, tree), sessions: tree.sessions, days: tree.days, weeks: tree.weeks,
                   program: tree.program, rejected: rejected,
                   warnings: BlockWarnings.new(@facts, sessions: tree.sessions, weeks: tree.weeks, program: tree.program).call)
      end

      # Container names (root, session, day, week): 1–120 characters, no red line.
      def self.name!(value, what)
        name = Validators.text(value)
        fail!("invalid #{what} name") unless Validators.name_ok?(name) && !RedLines.violates?(name)
        name
      end

      private

      def name(value)
        self.class.name!(value, "root")
      end

      def description(value)
        text = Validators.text(value).presence
        self.class.fail!("red line in the description") if RedLines.violates?(text)
        text&.truncate(DESCRIPTION_MAX)
      end

      # The new items the kept rows use, { ref => Outcome }.
      def used_items(new_items, tree)
        refs = (tree.sessions.values + tree.days.values).flat_map { |c| c[:rows] }.select { |r| r[:new] }.map { |r| r[:item] }
        new_items.valid.slice(*refs.uniq).transform_values { |entry| entry[:outcome] }
      end
    end
  end
end
