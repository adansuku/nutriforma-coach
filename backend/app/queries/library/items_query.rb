# frozen_string_literal: true

module Library
  # Lists an organization's library (NUTRI-045): the published global catalog
  # plus every item of its own (`Model.library_for`), ordered by name. Common
  # filters (all optional; an unknown `status`/`origin` value matches nothing):
  #   q          - accent-insensitive substring of the name (unaccent ILIKE)
  #   status     - draft | published
  #   origin     - global | organization
  #   favorites  - "true": only the user's favorites
  # Subclasses (one per kind) add their own filters in `filter`.
  class ItemsQuery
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

    # unaccent(name) ILIKE unaccent('%term%'), built with Arel (no SQL strings).
    def by_name(scope, term)
      pattern = Arel::Nodes.build_quoted("%#{model.sanitize_sql_like(term.to_s.strip)}%")
      scope.where(unaccent(model.arel_table[:name]).matches(unaccent(pattern)))
    end

    def unaccent(node)
      Arel::Nodes::NamedFunction.new("unaccent", [ node ])
    end

    def by_origin(scope, origin)
      case origin
      when "global" then scope.where(organization_id: nil)
      when "organization" then scope.where(organization_id: @organization.id)
      else scope.none
      end
    end

    def favorites(scope)
      scope.where(id: LibraryFavorite.where(user: @user, item_type: model.name).select(:item_id))
    end

    # "a,b" or ["a", "b"] → ["a", "b"] (blank entries dropped).
    def list(value)
      (value.is_a?(Array) ? value : value.to_s.split(",")).map { |entry| entry.to_s.strip }.compact_blank
    end

    def contains_all(scope, column, value)
      values = list(value)
      return scope if values.empty?

      array = Arel.sql(model.sanitize_sql_array([ "ARRAY[?]::varchar[]", values ]))
      scope.where(Arel::Nodes::InfixOperation.new("@>", model.arel_table[column], array))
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
