# frozen_string_literal: true

# Shared behavior for catalog entities (Food, Recipe, Exercise): draft/published
# status, AI-origin traceability and ownership. The user-facing generator only
# reads `global.published` records. See docs/02-datos/esquema-bd.md (AI
# traceability note).
#
# NUTRI-045: a row with `organization_id` is a private library item of that
# organization; NULL is the global catalog. Athlete-facing reads (generators,
# /v1 catalog, substitutions, backoffice) must always go through `global`.
module Catalogable
  extend ActiveSupport::Concern

  STATUSES = %w[draft published].freeze

  included do
    belongs_to :organization, optional: true
    belongs_to :created_by, class_name: "User", optional: true

    has_many :library_favorites, as: :item, dependent: :delete_all

    validates :status, inclusion: { in: STATUSES }

    scope :published, -> { where(status: "published") }
    scope :draft, -> { where(status: "draft") }
    scope :global, -> { where(organization_id: nil) }
    # Created by AI (NUTRI-055), whatever its review status.
    scope :ai_generated, -> { where.not(ai_origin: nil) }
    # What an organization's library shows: the published global catalog
    # plus every item of its own, whatever its status.
    scope :library_for, lambda { |organization|
      global.published.or(where(organization_id: organization.id))
    }
  end

  def published?
    status == "published"
  end

  def global?
    organization_id.nil?
  end

  # True when this record was created or enriched by AI (pending human review).
  def ai_generated?
    ai_origin.present?
  end
end
