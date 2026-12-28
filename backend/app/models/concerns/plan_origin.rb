# frozen_string_literal: true

# Who wrote a plan row (NUTRI-048): TrainingPlan, NutritionPlan, Session and
# Meal. `engine` is the rules engine (every row before NUTRI-048), `coach`
# a coach through the calendar, `ai` is reserved. `source_block` is the
# block a coach row was copied from (a snapshot: editing the block later
# doesn't change the row); the FK nulls it if the block is deleted.
module PlanOrigin
  extend ActiveSupport::Concern

  ORIGINS = %w[engine coach ai].freeze

  included do
    belongs_to :source_block, class_name: "Block", optional: true

    validates :origin, inclusion: { in: ORIGINS }
  end
end
