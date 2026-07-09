# frozen_string_literal: true

# Serializer for a substitution event (docs/03-api → /substitutions).
class SubstitutionSerializer
  FIELDS = %i[id type entity_id original_id new_id reason source created_at].freeze

  def self.call(substitution)
    FIELDS.index_with { |f| substitution.public_send(f) }
  end
end
