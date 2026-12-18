# frozen_string_literal: true

module Ai
  # What the coach (or staff) asks the AI for (NUTRI-055). Validated before a
  # generation is queued; stored as `ai_generations.brief` (#to_h) and
  # rebuilt from it in the job (.from_generation). Errors are i18n
  # (`activemodel.errors.models.ai/brief`).
  #   exercises: sport (required), level, equipment
  #   recipes:   diet, excluded_allergens, meal_type (sport optional)
  #   both:      count (1–10), goal (≤ 200), notes (≤ 500)
  class Brief
    include ActiveModel::Model
    include ActiveModel::Attributes

    LIST_FIELDS = %i[diet excluded_allergens].freeze
    # For `params.require(...).permit(*Ai::Brief::PERMITTED)`.
    PERMITTED = [ :kind, :count, :sport, :level, :equipment, :goal, :meal_type, :notes,
                  { diet: [], excluded_allergens: [] } ].freeze

    attribute :kind, :string
    attribute :count, :integer, default: 5
    attribute :sport, :string
    attribute :level, :string
    attribute :equipment, :string
    attribute :goal, :string
    attribute :meal_type, :string
    attribute :notes, :string
    attr_reader(*LIST_FIELDS)

    validates :kind, inclusion: { in: AiGeneration::KINDS }
    validates :count, numericality: { only_integer: true, in: AiGeneration::COUNT_RANGE }
    validates :sport, presence: true, if: :exercise?
    validates :level, inclusion: { in: Exercise::LEVELS }, allow_blank: true
    validates :equipment, inclusion: { in: Profile::EQUIPMENTS }, allow_blank: true
    validates :meal_type, inclusion: { in: Recipe::MEAL_TAGS }, allow_blank: true
    validates :goal, length: { maximum: 200 }
    validates :notes, length: { maximum: 500 }
    validate :sport_must_exist
    validate :lists_must_be_known

    def self.from_generation(generation)
      new(generation.brief.to_h.merge("kind" => generation.kind, "count" => generation.count))
    end

    def initialize(params = {})
      params = params.to_h.stringify_keys.slice(*self.class.attribute_names, *LIST_FIELDS.map(&:to_s))
      super(params.transform_values { |value| value.is_a?(String) ? value.strip.presence : value })
      @diet ||= []
      @excluded_allergens ||= []
    end

    def diet=(values)
      @diet = clean_list(values)
    end

    def excluded_allergens=(values)
      @excluded_allergens = clean_list(values)
    end

    def exercise?
      kind == "exercise"
    end

    def recipe?
      kind == "recipe"
    end

    # Allergens no ingredient may carry: the excluded ones plus those a diet
    # tag implies (gluten_free → gluten, lactose_free → lactosa).
    def forbidden_allergens
      implied = { "gluten_free" => "gluten", "lactose_free" => "lactosa" }.values_at(*diet).compact
      (excluded_allergens + implied).uniq
    end

    # Tags the backend sets on a generated recipe: the diet plus the meal slot.
    def recipe_tags
      (diet + [ meal_type ]).compact_blank.uniq
    end

    def to_h
      attributes.merge("diet" => diet, "excluded_allergens" => excluded_allergens)
    end

    private

    def clean_list(values)
      Array(values).map { |value| value.to_s.strip }.compact_blank.uniq
    end

    def sport_must_exist
      errors.add(:sport, :inclusion, value: sport) if sport.present? && !Sport.active.exists?(key: sport)
    end

    def lists_must_be_known
      { diet: Profile::DIET_PREFS, excluded_allergens: Profile::ALLERGIES }.each do |field, allowed|
        unknown = public_send(field) - allowed
        errors.add(field, :unknown_values, value: unknown.join(", ")) if unknown.any?
      end
    end
  end
end
