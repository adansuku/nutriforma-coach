# frozen_string_literal: true

# A calendar operation a coach ran on a client's plans (NUTRI-048): apply a
# block, copy a range, move an item, reapply an apply, or write an engine
# draft. The latest not-undone operation of a client is the one undo
# reverts (a stack). `payload` (written by Calendar::Writer) holds:
#   created → { "training_plans" | "nutrition_plans" | "sessions" | "meals" => [ids] }
#   removed → { "sessions" => [row attrs + "session_exercises" => [attrs]],
#               "meals" => [row attrs] } (restored with their original ids)
#   moved   → [{ "type", "id", "from_plan_id", "from_day", "from_position" }]
#   options → what the operation was asked (dates, weekdays, meal_type…),
#             so a reapply repeats it.
# See docs/02-datos/esquema-bd.md → CALENDAR_OPERATION.
class CalendarOperation < ApplicationRecord
  KINDS = %w[apply copy move reapply engine_draft].freeze
  MODES = %w[replace append].freeze
  REAPPLICABLE_KINDS = %w[apply reapply].freeze

  belongs_to :organization
  belongs_to :client, class_name: "User"
  belongs_to :performed_by, class_name: "User", optional: true
  belongs_to :block, optional: true
  belongs_to :reapplied_from, class_name: "CalendarOperation", optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :mode, inclusion: { in: MODES }, allow_nil: true
  validate :payload_must_be_a_hash

  scope :not_undone, -> { where(undone_at: nil) }
  scope :latest_first, -> { order(created_at: :desc, id: :desc) }

  def undone?
    undone_at.present?
  end

  def reapplicable?
    REAPPLICABLE_KINDS.include?(kind) && !undone?
  end

  private

  def payload_must_be_a_hash
    errors.add(:payload, :invalid) unless payload.is_a?(Hash)
  end
end
