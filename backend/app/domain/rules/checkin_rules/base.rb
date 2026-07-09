# frozen_string_literal: true

module Rules
  module CheckinRules
    # Base for a single check-in adjustment rule. Subclasses implement
    # #applies? and #adjustment. Rules are pure: they read the context and
    # config, and return an Adjustment. Priority orders which rule wins when
    # several match (safety > recovery > adherence > calories > comfort).
    class Base
      def self.code
        name.split("::").last.sub(/\ARule/, "R") # RuleR1 -> R1
      end

      def initialize(context, config: Config.default)
        @ctx = context
        @config = config
        @cfg = config.section("checkin")
      end

      # Override in subclasses.
      def applies?
        false
      end

      # Override in subclasses to return an Adjustment.
      def adjustment
        Adjustment.none
      end

      # Lower number = higher priority.
      def self.priority
        100
      end

      protected

      attr_reader :ctx, :config, :cfg

      def adherence_high?
        (ctx.adherence_pct || 0) >= cfg["adherence_threshold"]
      end
    end
  end
end
