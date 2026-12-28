# frozen_string_literal: true

# One AI image generation of an image style (NUTRI-057). `purpose`
# `preview`: a style preview on a sample library item (Images::StartPreview →
# ImagePreviewJob → Images::RunPreview). `item` (NUTRI-058): a draft image of
# a recipe or exercise (the `sample`, here the target item), started by
# Images::StartItem / StartBatch, run by ImageItemJob; once succeeded it waits
# for review (`review_status` pending → approved | discarded, Images::Approve /
# Discard) and never touches the item until approved. `provider`
# and `model` are the ones actually used (the fake when the real provider
# has no key), `estimated_cost_usd` what they cost per image. Outcome:
# `image` attached when succeeded, else an `error_code` (`images.error_codes`).
# `organization_id` NULL is a staff generation of a global style.
class ImageGeneration < ApplicationRecord
  STATUSES = %w[queued running succeeded failed].freeze
  FINISHED_STATUSES = %w[succeeded failed].freeze
  ERROR_CODES = %w[provider_error sample_missing timed_out].freeze
  SAMPLE_TYPES = ImageStyle::SAMPLE_MODELS.values.freeze
  PURPOSES = %w[preview item].freeze
  REVIEW_STATUSES = %w[pending approved discarded].freeze
  VARIATION_NOTE_MAX = 200
  # Provider failures of an item generation are retried this many times.
  MAX_RETRIES = 2
  # Queued or running this long after creation means its worker died;
  # AiGenerationSweepJob fails it with `timed_out`, as AiGeneration.
  STALE_AFTER = 30.minutes

  belongs_to :image_style
  belongs_to :organization, optional: true
  belongs_to :user, optional: true
  belongs_to :admin, optional: true
  # The sample item (a deleted one reads as nil → `sample_missing`).
  belongs_to :sample, polymorphic: true, optional: true
  has_many :ai_usages, dependent: :nullify
  has_one_attached :image

  validates :status, inclusion: { in: STATUSES }
  validates :purpose, inclusion: { in: PURPOSES }
  validates :review_status, inclusion: { in: REVIEW_STATUSES }, allow_nil: true
  validates :variation_note, length: { maximum: VARIATION_NOTE_MAX }
  validates :error_code, inclusion: { in: ERROR_CODES }, allow_nil: true
  validates :sample_type, inclusion: { in: SAMPLE_TYPES }
  validates :sample_id, :provider, :model, :prompt, :aspect_ratio, presence: true
  validates :estimated_cost_usd, numericality: { greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :global, -> { where(organization_id: nil) }
  scope :for_organization, ->(organization) { where(organization_id: organization.id) }
  scope :unfinished, -> { where.not(status: FINISHED_STATUSES) }
  scope :stale, ->(now = Time.current) { unfinished.where(created_at: ...(now - STALE_AFTER)) }
  scope :previews, -> { where(purpose: "preview") }
  scope :for_items, -> { where(purpose: "item") }
  scope :pending_review, -> { where(purpose: "item", review_status: "pending") }
  # Drafts someone can still review: an item deleted meanwhile takes its own out.
  scope :reviewable, lambda {
    pending_review.where(status: "succeeded").where(
      "(sample_type = 'Recipe' AND EXISTS (SELECT 1 FROM recipes WHERE recipes.id = image_generations.sample_id)) OR " \
      "(sample_type = 'Exercise' AND EXISTS (SELECT 1 FROM exercises WHERE exercises.id = image_generations.sample_id))"
    )
  }
  scope :for_item, ->(item) { where(sample_type: item.class.name, sample_id: item.id) }
  scope :in_month, ->(time = Time.current) { where(created_at: time.all_month) }

  # Estimated USD spent on images this month by an organization (nil: the
  # global styles of staff). Failed generations are left out: a provider
  # error is not billed. Images::Quota compares it with the monthly budget.
  def self.monthly_cost_usd(organization, now: Time.current)
    scope = organization ? for_organization(organization) : global
    scope.in_month(now).where.not(status: "failed").sum(:estimated_cost_usd)
  end

  def item?
    purpose == "item"
  end

  def finished?
    FINISHED_STATUSES.include?(status)
  end
end
