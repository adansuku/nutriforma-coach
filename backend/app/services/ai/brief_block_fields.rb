# frozen_string_literal: true

module Ai
  # The block fields of an Ai::Brief (NUTRI-056): which kind they apply to,
  # their defaults and ranges. Included by Ai::Brief, which calls
  # #apply_block_rules once its attributes are assigned: block kinds get
  # count 1 and their defaults (weeks 4 for a program, days_per_week 3 for a
  # week or program); a field that doesn't apply to the kind is dropped.
  # All limits are PROVISIONAL (NUTRI-056 spec).
  module BriefBlockFields
    extend ActiveSupport::Concern

    BLOCK_ATTRIBUTES = %w[weeks days_per_week session_minutes kcal meals_per_day client_id].freeze
    WEEKS_RANGE = (2..16)
    DEFAULT_WEEKS = 4
    DAYS_PER_WEEK_RANGE = (1..7)
    DEFAULT_DAYS_PER_WEEK = 3
    SESSION_MINUTES_RANGE = (15..240)
    MEALS_PER_DAY_RANGE = (2..6)
    WEEKLY_KINDS = %w[training_week training_program].freeze

    included do
      attribute :weeks, :integer
      attribute :days_per_week, :integer
      attribute :session_minutes, :integer
      attribute :kcal, :integer
      attribute :meals_per_day, :integer
      attribute :client_id, :string

      validates :weeks, numericality: { only_integer: true, in: WEEKS_RANGE }, if: :program?
      validates :days_per_week, numericality: { only_integer: true, in: DAYS_PER_WEEK_RANGE }, if: :weekly?
      validates :session_minutes, numericality: { only_integer: true, in: SESSION_MINUTES_RANGE }, allow_nil: true
      validates :kcal, numericality: { only_integer: true, in: Nutrition::BlockTarget::KCAL_RANGE }, allow_nil: true
      validates :meals_per_day, numericality: { only_integer: true, in: MEALS_PER_DAY_RANGE }, allow_nil: true
    end

    # A whole block (NUTRI-056) rather than library items.
    def block?
      AiGeneration::BLOCK_KINDS.include?(kind)
    end

    def training_block?
      AiGeneration::TRAINING_BLOCK_KINDS.include?(kind)
    end

    def nutrition_block?
      AiGeneration::NUTRITION_BLOCK_KINDS.include?(kind)
    end

    def program?
      kind == "training_program"
    end

    # A training week or program: it has sessions per week.
    def weekly?
      WEEKLY_KINDS.include?(kind)
    end

    private

    def apply_block_rules
      return clear(*BLOCK_ATTRIBUTES, :injury_areas) unless block?

      self.count = 1
      self.weeks ||= DEFAULT_WEEKS if program?
      self.days_per_week ||= DEFAULT_DAYS_PER_WEEK if weekly?
      clear(:weeks) unless program?
      clear(:days_per_week) unless weekly?
      clear(:session_minutes, :injury_areas) unless training_block?
      clear(:kcal, :meals_per_day) unless nutrition_block?
    end

    def clear(*fields)
      fields.each { |field| field.to_s == "injury_areas" ? @injury_areas = [] : public_send(:"#{field}=", nil) }
    end
  end
end
