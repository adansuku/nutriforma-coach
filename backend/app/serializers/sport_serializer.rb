# frozen_string_literal: true

# Serializer for a sport (docs/03-api → /sports). Names and labels are
# resolved through i18n in the request locale.
class SportSerializer
  def self.call(sport)
    {
      key: sport.key,
      name: sport.name,
      icon: sport.icon,
      engine_supported: sport.engine_supported,
      session_types: labelled(sport.session_types, "sports.session_types"),
      metrics: labelled(sport.metrics, "sports.metrics")
    }
  end

  def self.labelled(keys, scope)
    keys.map { |key| { key: key, name: I18n.t(key, scope: scope, default: key.humanize) } }
  end
  private_class_method :labelled
end
