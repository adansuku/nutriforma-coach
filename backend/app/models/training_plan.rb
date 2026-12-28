# frozen_string_literal: true

# Weekly training plan (regenerated after each check-in, or written by a
# coach through the calendar, NUTRI-048). Sessions are ordered by day, then
# their position within the day.
# See docs/02-datos/esquema-bd.md → TRAINING_PLAN.
class TrainingPlan < ApplicationRecord
  include PlanOrigin
  include PlanListOrder

  belongs_to :user
  belongs_to :phase, optional: true
  has_many :sessions, -> { order(:day, :position) }, dependent: :destroy, inverse_of: :training_plan

  STATUSES = %w[active completed draft].freeze

  validates :status, inclusion: { in: STATUSES }, allow_nil: true
end
