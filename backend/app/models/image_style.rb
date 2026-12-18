# frozen_string_literal: true

# An image style (NUTRI-057): provider, model, prompts, framing, LoRA/style
# URL, seed and reference images that give AI images (NUTRI-058) a
# controlled visual identity. `organization_id` NULL is a global style,
# managed by staff. At most one style is `active` per scope (organization or
# global) and item kind; Images::SaveStyle switches it in a transaction and
# ImageStyle.effective_for picks the one that applies.
class ImageStyle < ApplicationRecord
  ITEM_KINDS = %w[recipe exercise].freeze
  # Default first (docs/08-diseno/imagenes.md: catalog images are 16:9).
  ASPECT_RATIOS = %w[16:9 4:3 1:1 3:4 9:16].freeze
  NAME_MAX = 80
  BASE_PROMPT_MAX = 2000
  NEGATIVE_PROMPT_MAX = 1000
  STYLE_URL_MAX = 500
  SEED_RANGE = (0..2_147_483_647)
  REFERENCE_IMAGE_TYPES = %w[image/png image/jpeg image/webp].freeze
  REFERENCE_IMAGE_MAX_BYTES = 5.megabytes
  REFERENCE_IMAGES_MAX = 4
  # The model of the item a style draws (sample of a preview, NUTRI-058 target).
  SAMPLE_MODELS = { "recipe" => "Recipe", "exercise" => "Exercise" }.freeze

  belongs_to :organization, optional: true
  belongs_to :created_by, class_name: "User", optional: true
  # A style that drew item images (NUTRI-058) cannot be deleted: it would take
  # their files with it (approved ones are live `image_url`s) and their cost
  # out of the month's budget. Before the has_many, whose destroy comes after.
  before_destroy :refuse_with_item_images, unless: :destroyed_by_association
  # Destroyed one by one so their preview images are purged too.
  has_many :image_generations, dependent: :destroy
  has_many_attached :reference_images

  # Browsers submit a textarea's line breaks as CRLF but count each one as a
  # single character (maxlength, char-count), so the limits count LF too.
  normalizes :base_prompt, :negative_prompt, with: ->(prompt) { prompt.to_s.gsub("\r\n", "\n") }

  validates :name, presence: true, length: { maximum: NAME_MAX }
  validates :item_kind, inclusion: { in: ITEM_KINDS }
  validates :provider, inclusion: { in: ->(_style) { Images::Config.providers } }
  validates :base_prompt, presence: true, length: { maximum: BASE_PROMPT_MAX }
  validates :negative_prompt, length: { maximum: NEGATIVE_PROMPT_MAX }
  validates :aspect_ratio, inclusion: { in: ASPECT_RATIOS }
  validates :style_url, length: { maximum: STYLE_URL_MAX }
  validates :seed, numericality: { only_integer: true, in: SEED_RANGE }, allow_nil: true
  # Images::SaveStyle deactivates the previous one first; this is the net.
  validates :active, uniqueness: { scope: %i[organization_id item_kind], conditions: -> { where(active: true) },
                                   message: :one_active }, if: :active?
  validate :model_of_provider
  validate :style_url_https
  validate :reference_images_allowed

  scope :global, -> { where(organization_id: nil) }
  scope :for_organization, ->(organization) { where(organization_id: organization.id) }
  scope :active, -> { where(active: true) }
  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # The style that applies to new images of `item_kind` in `organization`:
  # its own active style, else the active global one, else nil. A nil
  # organization only looks at the global styles.
  def self.effective_for(organization, item_kind)
    own = organization && for_organization(organization).active.find_by(item_kind: item_kind.to_s)
    own || global.active.find_by(item_kind: item_kind.to_s)
  end

  def global?
    organization_id.nil?
  end

  # Recipe or Exercise.
  def sample_model
    SAMPLE_MODELS.fetch(item_kind).constantize
  end

  private

  def refuse_with_item_images
    return unless image_generations.for_items.where.not(status: "failed").exists?

    errors.add(:base, :in_use)
    throw :abort
  end

  def model_of_provider
    return if errors.include?(:provider)

    errors.add(:model, :inclusion) unless Images::Config.models_for(provider).include?(model.to_s)
  end

  def style_url_https
    return if style_url.blank?

    uri = URI.parse(style_url)
    errors.add(:style_url, :https_url) unless uri.is_a?(URI::HTTPS) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:style_url, :https_url)
  end

  def reference_images_allowed
    attachments = reference_images.attachments
    if attachments.size > REFERENCE_IMAGES_MAX
      errors.add(:reference_images, :too_many, count: REFERENCE_IMAGES_MAX)
    end
    attachments.each do |attachment|
      blob = attachment.blob
      errors.add(:reference_images, :content_type) unless REFERENCE_IMAGE_TYPES.include?(blob.content_type)
      if blob.byte_size > REFERENCE_IMAGE_MAX_BYTES
        errors.add(:reference_images, :too_large, count: REFERENCE_IMAGE_MAX_BYTES / 1.megabyte)
      end
    end
  end
end
