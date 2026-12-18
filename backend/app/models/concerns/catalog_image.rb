# frozen_string_literal: true

# Provenance of a catalog photo. `image_url` alone does not say whether a photo
# is stock, ours or AI-generated, and that matters for licensing and for the AI
# review flow (docs/08-diseno/imagenes.md).
#
# `placeholder` is a display value, not a stored one: a record with no photo has
# no origin at all, so the seed can refill it later and the admin never shows a
# credit for a missing image.
module CatalogImage
  extend ActiveSupport::Concern

  IMAGE_ORIGINS = %w[stock own ai].freeze
  MAX_URL_LENGTH = 500
  HTTPS_URL = %r{\Ahttps://[^\s/]+(/\S*)?\z}

  included do
    # Set by Images::Approve (NUTRI-058) for the URL of an image stored by the
    # app itself: absolute and permanent, but plain http in development/test.
    attr_accessor :trusted_image_url

    before_validation :normalize_image_metadata

    validates :image_origin, inclusion: { in: IMAGE_ORIGINS }, allow_blank: true
    validates :image_origin, presence: true, if: -> { image_url.present? }
    validates :image_url, length: { maximum: MAX_URL_LENGTH }, allow_blank: true
    validate :image_url_is_https
  end

  # What the UI renders: the stored origin, or the brand fallback when there is
  # no photo.
  def image_source
    image_url.present? ? image_origin : "placeholder"
  end

  private

  # Empty strings from the admin form mean "no origin", not an invalid value,
  # and a record without a photo must not keep a stale origin or credit.
  def normalize_image_metadata
    self.image_url = image_url.to_s.strip.presence
    self.image_origin = image_origin.presence
    self.image_credit = image_credit.presence
    return if image_url.present?

    self.image_origin = nil
    self.image_credit = nil
  end

  def image_url_is_https
    return if image_url.blank? || trusted_image_url || image_url.match?(HTTPS_URL)
    # An unchanged URL was accepted when it was set (an approved one, above).
    return unless image_url_changed?

    errors.add(:image_url, :invalid_url)
  end
end
