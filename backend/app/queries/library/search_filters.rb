# frozen_string_literal: true

module Library
  # Arel filter helpers shared by the library and block queries (NUTRI-045,
  # NUTRI-046). The including class defines `model`.
  module SearchFilters
    private

    # unaccent(name) ILIKE unaccent('%term%'), built with Arel (no SQL strings).
    def by_name(scope, term)
      pattern = Arel::Nodes.build_quoted("%#{model.sanitize_sql_like(term.to_s.strip)}%")
      scope.where(unaccent(model.arel_table[:name]).matches(unaccent(pattern)))
    end

    def unaccent(node)
      Arel::Nodes::NamedFunction.new("unaccent", [ node ])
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
  end
end
