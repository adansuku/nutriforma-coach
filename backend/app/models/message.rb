# frozen_string_literal: true

# A message of a Conversation (NUTRI-060). Created through Messages::Send,
# which validates the anchors against the client's own plans.
# See docs/02-datos/esquema-bd.md → MESSAGE.
class Message < ApplicationRecord
  BODY_MAX_LENGTH = 2000
  IMAGE_URL_MAX_LENGTH = 2048

  belongs_to :conversation
  belongs_to :sender, class_name: "User"
  belongs_to :session, optional: true
  belongs_to :meal, optional: true

  validates :body, presence: true, length: { maximum: BODY_MAX_LENGTH }
  validates :image_url, length: { maximum: IMAGE_URL_MAX_LENGTH }, allow_nil: true
  validate :image_url_is_https
  validate :single_anchor

  # Everything a thread renders (sender, link, anchor with its plan date and
  # recipe title) in a fixed number of queries.
  scope :for_thread, -> { includes(:sender, { session: :training_plan }, { meal: %i[nutrition_plan recipe] }, conversation: :coach_client) }

  private

  # Provisional: no storage service exists, so an attachment is an https URL.
  def image_url_is_https
    return if image_url.nil?

    uri = URI.parse(image_url)
    errors.add(:image_url, :invalid) unless uri.is_a?(URI::HTTPS) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:image_url, :invalid)
  end

  def single_anchor
    errors.add(:base, :single_anchor) if session_id && meal_id
  end
end
