# frozen_string_literal: true

# Event recorded when the user marks an exercise, a session or a meal of the
# plan as done (NUTRI-024). One row per (user, kind, entity): marking is
# idempotent and unmarking deletes the row. entity_id has no FK so the event
# survives the in-place regeneration of the plan.
# See docs/02-datos/esquema-bd.md → COMPLETION.
class Completion < ApplicationRecord
  belongs_to :user

  KINDS   = %w[exercise session meal].freeze
  SOURCES = %w[user auto].freeze

  validates :kind, inclusion: { in: KINDS }
  validates :source, inclusion: { in: SOURCES }
  validates :entity_id, :plan_id, :completed_at, presence: true

  scope :for_plan, ->(plan) { where(user_id: plan.user_id, plan_id: plan.id) }

  # { entity_id => Completion } for the current relation: one query, then
  # O(1) lookups while serializing a plan.
  def self.by_entity
    all.index_by(&:entity_id)
  end

  # Distinct plan days with a completed session (check-in's workouts_done).
  # Counted by plan_id, so regenerating the week does not lower it.
  def self.workout_days(plan)
    return 0 unless plan

    for_plan(plan).where(kind: "session").distinct.count(:day)
  end
end
