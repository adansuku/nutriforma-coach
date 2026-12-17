# frozen_string_literal: true

module Library
  # Lists an organization's library (NUTRI-045): the published global catalog
  # plus every item of its own (`Model.library_for`), ordered by name. Common
  # filters (all optional; an unknown `status`/`origin` value matches nothing):
  #   q          - accent-insensitive substring of the name (unaccent ILIKE)
  #   status     - draft | published
  #   origin     - global | organization
  #   favorites  - "true": only the user's favorites (none for an actor
  #                without an account, the staff's SupportActor)
  # Subclasses (one per kind) add their own filters in `filter`.
  class ItemsQuery
    include SearchFilters

    ORIGINS = %w[global organization].freeze

    def initialize(organization:, user:)
      @organization = organization
      @user = user
    end

    def call(filters = {})
      filters = filters.to_h.symbolize_keys
      scope = base_relation
      scope = by_name(scope, filters[:q]) if filters[:q].present?
      scope = scope.where(status: filters[:status].to_s) if filters[:status].present?
      scope = by_origin(scope, filters[:origin].to_s) if filters[:origin].present?
      scope = favorites(scope) if ActiveModel::Type::Boolean.new.cast(filters[:favorites])
      filter(scope, filters).order(:name, :id)
    end

    private

    def model
      raise NotImplementedError, "#{self.class} must define #model"
    end

    def base_relation
      model.library_for(@organization)
    end

    def filter(scope, _filters)
      scope
    end

    def by_origin(scope, origin)
      case origin
      when "global" then scope.where(organization_id: nil)
      when "organization" then scope.where(organization_id: @organization.id)
      else scope.none
      end
    end

    def favorites(scope)
      return scope.none if @user&.id.nil?

      scope.where(id: LibraryFavorite.where(user_id: @user.id, item_type: model.name).select(:item_id))
    end

    # Numeric bounds; a value that isn't a number is ignored.
    def in_range(scope, column, min, max)
      min = Float(min, exception: false) if min.present?
      max = Float(max, exception: false) if max.present?
      scope = scope.where(column => min..) if min.is_a?(Float)
      scope = scope.where(column => ..max) if max.is_a?(Float)
      scope
    end
  end
end
