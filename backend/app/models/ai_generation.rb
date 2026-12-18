# frozen_string_literal: true

# One AI generation of library items (NUTRI-055): a validated brief
# (Ai::Brief, stored in `brief`) that Ai::RunGeneration turns into `count`
# draft exercises or recipes. `organization_id` NULL is a staff generation of
# global content. Outcome: `item_ids` (the drafts created), `rejected`
# ([{ "index", "name", "reasons" }], reasons are codes under
# `ai.rejection_reasons`) and, when failed, an `error_code` (`ai.error_codes`).
class AiGeneration < ApplicationRecord
  KINDS = %w[exercise recipe].freeze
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
  has_many :ai_usages, dependent: :nullify

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :count, numericality: { only_integer: true, in: COUNT_RANGE }
  validates :error_code, inclusion: { in: ERROR_CODES }, allow_nil: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :global, -> { where(organization_id: nil) }
  scope :unfinished, -> { where.not(status: FINISHED_STATUSES) }
  scope :stale, ->(now = Time.current) { unfinished.where(created_at: ...(now - STALE_AFTER)) }

  def finished?
    FINISHED_STATUSES.include?(status)
  end

  def item_model
    kind == "recipe" ? Recipe : Exercise
  end

  # The drafts this generation created that still exist.
  def items
    item_model.where(id: item_ids)
  end
end
