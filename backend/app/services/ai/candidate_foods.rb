# frozen_string_literal: true

module Ai
  # Foods an AI recipe may use (NUTRI-055): the published foods of the
  # organization's library (global published + its own published), or the
  # global published catalog for staff (no organization), minus every food
  # carrying a forbidden allergen of the brief (excluded + diet-implied).
  # At most LIMIT by name; BLOCK_LIMIT for a block brief (NUTRI-056), whose
  # prompt also lists the candidate recipes.
  class CandidateFoods
    LIMIT = 200
    BLOCK_LIMIT = 120

    def self.for(organization:, brief:)
      new(organization: organization, brief: brief).call
    end

    def initialize(organization:, brief:)
      @organization = organization
      @forbidden = brief.forbidden_allergens
      @limit = brief.block? ? BLOCK_LIMIT : LIMIT
    end

    def call
      scope = @organization ? Food.library_for(@organization).published : Food.global.published
      if @forbidden.any?
        scope = scope.where("NOT (COALESCE(foods.allergens, '{}') && ARRAY[?]::varchar[])", @forbidden)
      end
      scope.order(:name, :id).limit(@limit).to_a
    end
  end
end
