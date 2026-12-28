# frozen_string_literal: true

module Ai
  module Validators
    # One AI exercise (NUTRI-055): name 1–120, type ∈ TYPES, level ∈ LEVELS,
    # sport = the brief's, metrics ⊆ the sport's metrics, no red line. Only
    # existing Exercise columns come out. `equipment` is the brief's when it
    # sets one (home/gym), else the model's if known.
    class Exercise
      def initialize(sport:, allowed_metrics:, equipment: nil)
        @sport = sport
        @allowed_metrics = allowed_metrics
        @equipment = equipment
      end

      def call(item)
        return Outcome.new(attributes: {}, ingredients: nil, reasons: [ "invalid_item" ]) unless item.is_a?(Hash)

        attributes = attributes_of(item)
        Outcome.new(attributes: attributes, ingredients: nil, reasons: reasons_for(attributes, item))
      end

      private

      def attributes_of(item)
        {
          name: Validators.text(item["name"]), type: item["type"], level: item["level"], sport: item["sport"],
          muscle_group: Validators.text(item["muscle_group"]).presence,
          equipment: @equipment.presence || (::Profile::EQUIPMENTS.include?(item["equipment"]) ? item["equipment"] : nil),
          metrics: Array(item["metrics"]).map(&:to_s).uniq
        }
      end

      def reasons_for(attributes, item)
        reasons = []
        reasons << "invalid_name" unless Validators.name_ok?(attributes[:name])
        reasons << "invalid_type" unless ::Exercise::TYPES.include?(attributes[:type])
        reasons << "invalid_level" unless ::Exercise::LEVELS.include?(attributes[:level])
        reasons << "sport_mismatch" unless attributes[:sport] == @sport
        reasons << "invalid_metrics" unless item["metrics"].is_a?(Array) && (attributes[:metrics] - @allowed_metrics).empty?
        reasons << "red_line" if RedLines.violates?(attributes[:name], attributes[:muscle_group])
        reasons
      end
    end
  end
end
