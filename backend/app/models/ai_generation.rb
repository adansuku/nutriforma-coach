# frozen_string_literal: true

# One AI generation (NUTRI-055): a validated brief (Ai::Brief, stored in
# `brief`) that Ai::RunGeneration turns into drafts:
#   - item kinds (exercise, recipe): `count` draft library items;
#   - block kinds (NUTRI-056: a training session/week/program or a nutrition
#     day/week, count always 1): a draft block tree whose root is `block`,
#     plus the new library drafts it needed in `item_ids`, and the soft-rule
#     `warnings` ([{ "code", "params" }], codes under `ai.warnings`).
# `organization_id` NULL is a staff generation of global content (item kinds
# only). Outcome: `item_ids`, `rejected` ([{ "index", "name", "reasons" }],
# reasons are codes under `ai.rejection_reasons`) and, when failed, an
# `error_code` (`ai.error_codes`).
class AiGeneration < ApplicationRecord
  ITEM_KINDS = %w[exercise recipe].freeze
  BLOCK_KINDS = %w[training_session training_week training_program nutrition_day nutrition_week].freeze
  TRAINING_BLOCK_KINDS = %w[training_session training_week training_program].freeze
  NUTRITION_BLOCK_KINDS = %w[nutrition_day nutrition_week].freeze
  KINDS = (ITEM_KINDS + BLOCK_KINDS).freeze
  STATUSES = %w[queued running succeeded partial failed].freeze
  FINISHED_STATUSES = %w[succeeded partial failed].freeze
  ERROR_CODES = %w[quota_exceeded refused invalid_output client_error timed_out].freeze
  COUNT_RANGE = (1..10)
  # A generation still queued or running this long after it was created lost
  # its worker; AiGenerationSweepJob fails it so its card stops polling.
  STALE_AFTER = 30.minutes

  belongs_to :organization, optional: true
  belongs_to :user, optional: true
  belongs_to :admin, optional: true
  # The root block of a block generation (nullified when the block is deleted).
  belongs_to :block, optional: true
  has_many :ai_usages, dependent: :nullify

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :count, numericality: { only_integer: true, in: COUNT_RANGE }
  validates :error_code, inclusion: { in: ERROR_CODES }, allow_nil: true
  validates :count, numericality: { equal_to: 1 }, if: :block?

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :global, -> { where(organization_id: nil) }
  scope :unfinished, -> { where.not(status: FINISHED_STATUSES) }
  scope :stale, ->(now = Time.current) { unfinished.where(created_at: ...(now - STALE_AFTER)) }

  def finished?
    FINISHED_STATUSES.include?(status)
  end

  # A whole block (NUTRI-056) rather than library items.
  def block?
    BLOCK_KINDS.include?(kind)
  end

  # Model of `item_ids`: recipes for the recipe and nutrition kinds,
  # exercises otherwise.
  def item_model
    kind == "recipe" || NUTRITION_BLOCK_KINDS.include?(kind) ? Recipe : Exercise
  end

  # The drafts this generation created that still exist.
  def items
    item_model.where(id: item_ids)
  end
end
