# frozen_string_literal: true

module Ai
  # What the coach (or staff) asks the AI for (NUTRI-055, block kinds
  # NUTRI-056). Validated before a generation is queued; stored as
  # `ai_generations.brief` (#to_h) and rebuilt from it in the job
  # (.from_generation). Errors are i18n (`activemodel.errors.models.ai/brief`).
  #   exercises: sport (required), level, equipment
  #   recipes:   diet, excluded_allergens, meal_type (sport optional)
  #   item kinds: count (1–10)
  #   block kinds (count always 1): level, equipment, diet, excluded_allergens,
  #     client_id (Ai::ClientFacts) and, per kind (BlockFields):
  #       training:  sport (required), session_minutes (15–240), injury_areas
  #       program:   weeks (2–16, default 4)
  #       week/program: days_per_week (1–7, default 3)
  #       nutrition: kcal (Nutrition::BlockTarget::KCAL_RANGE), meals_per_day (2–6)
  #   all:       goal (≤ 200), notes (≤ 500)
  # A block field that doesn't apply to the kind is dropped.
  class Brief
    include ActiveModel::Model
    include ActiveModel::Attributes
    include BriefBlockFields

    LIST_FIELDS = %i[diet excluded_allergens injury_areas].freeze
    # For `params.require(...).permit(*Ai::Brief::PERMITTED)`.
    PERMITTED = [ :kind, :count, :sport, :level, :equipment, :goal, :meal_type, :notes,
                  :weeks, :days_per_week, :session_minutes, :kcal, :meals_per_day, :client_id,
                  { diet: [], excluded_allergens: [], injury_areas: [] } ].freeze

    attribute :kind, :string
    attribute :count, :integer, default: 5
    attribute :sport, :string
    attribute :level, :string
    attribute :equipment, :string
    attribute :goal, :string
    attribute :meal_type, :string
    attribute :notes, :string
    attr_reader(*LIST_FIELDS)
    # The cleaned params the brief was built from, before defaults (what
    # Ai::ClientFacts merges into).
    attr_reader :given

    validates :kind, inclusion: { in: AiGeneration::KINDS }
    validates :count, numericality: { only_integer: true, in: AiGeneration::COUNT_RANGE }
    validates :sport, presence: true, if: -> { exercise? || training_block? }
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
      @given = params.transform_values { |value| value.is_a?(String) ? value.strip.presence : value }
      super(@given)
      LIST_FIELDS.each { |field| instance_variable_set(:"@#{field}", public_send(field) || []) }
      apply_block_rules
    end

    def diet=(values)
      @diet = clean_list(values)
    end

    def excluded_allergens=(values)
      @excluded_allergens = clean_list(values)
    end

    def injury_areas=(values)
      @injury_areas = clean_list(values)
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

    # Item kinds keep their NUTRI-055 shape (no block fields).
    def to_h
      lists = { "diet" => diet, "excluded_allergens" => excluded_allergens }
      return attributes.except(*BLOCK_ATTRIBUTES).merge(lists) unless block?

      attributes.merge(lists, "injury_areas" => injury_areas)
    end

    private

    def clean_list(values)
      Array(values).map { |value| value.to_s.strip }.compact_blank.uniq
    end

    def sport_must_exist
      errors.add(:sport, :inclusion, value: sport) if sport.present? && !Sport.active.exists?(key: sport)
    end

    def lists_must_be_known
      { diet: Profile::DIET_PREFS, excluded_allergens: Profile::ALLERGIES,
        injury_areas: Rules::InjuryZoneMap::ZONES.keys }.each do |field, allowed|
        unknown = public_send(field) - allowed
        errors.add(field, :unknown_values, value: unknown.join(", ")) if unknown.any?
      end
    end
  end
end
