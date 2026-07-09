# frozen_string_literal: true

# Shared behavior for catalog entities (Food, Recipe, Exercise): draft/published
# status and AI-origin traceability. The user-facing generator only reads
# `published` records. See docs/02-datos/esquema-bd.md (AI traceability note).
module Catalogable
  extend ActiveSupport::Concern

  STATUSES = %w[draft published].freeze

  included do
    validates :status, inclusion: { in: STATUSES }

    scope :published, -> { where(status: "published") }
    scope :draft, -> { where(status: "draft") }
  end

  def published?
    status == "published"
  end

  # True when this record was created or enriched by AI (pending human review).
  def ai_generated?
    ai_origin.present?
  end
end
