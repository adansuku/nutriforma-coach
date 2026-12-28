# frozen_string_literal: true

module Ai
  # What a block brief takes from a client (NUTRI-056). `client_id` is a
  # coach_clients id: an active link of the organization inside the actor's
  # reach (CoachClientPolicy::Scope, as the clients list). Out of reach,
  # archived or unknown → nil (the brief gets a `client_id` error).
  #
  # Only training/nutrition facts leave this class, never the client's name or
  # email: injury areas of the profile that are known zones
  # (Rules::InjuryZoneMap), allergies, diet preferences, the current
  # nutrition plan's target_kcal (when within the brief's range), and the
  # profile's sport, level, equipment and days_per_week.
  #
  # #merge_into(brief) → a new Ai::Brief built from what the coach typed plus
  # the facts: injury_areas / excluded_allergens / diet are unions; kcal,
  # sport, level, equipment and days_per_week only fill blanks.
  class ClientFacts
    LISTS = { "injury_areas" => :injury_areas, "excluded_allergens" => :allergies, "diet" => :diet_prefs }.freeze
    BLANKS = %w[kcal sport level equipment days_per_week].freeze

    attr_reader :injury_areas, :allergies, :diet_prefs, :values

    def self.find(organization:, actor:, client_id:)
      return if organization.nil? || actor.nil? || client_id.blank?

      link = CoachClientPolicy::Scope.new(actor, organization.coach_clients.active).resolve
                                     .includes(client: { profile: :injuries }).find_by(id: client_id)
      new(link.client) if link&.client
    end

    def initialize(client)
      profile = client.profile
      @injury_areas = known_zones(profile&.injuries&.map(&:area))
      @allergies = Array(profile&.allergies)
      @diet_prefs = Array(profile&.diet_prefs)
      @values = { "kcal" => target_kcal(client), "sport" => profile&.sport, "level" => profile&.level,
                  "equipment" => profile&.equipment, "days_per_week" => profile&.days_per_week }.compact
    end

    def merge_into(brief)
      params = brief.given.dup
      LISTS.each { |key, fact| params[key] = (Array(params[key]) + public_send(fact)).uniq }
      BLANKS.each { |key| params[key] = values[key] if params[key].blank? && values.key?(key) }
      Brief.new(params)
    end

    private

    def known_zones(areas)
      Array(areas).map { |area| Rules::InjuryZoneMap.normalize(area) }
                  .select { |area| Rules::InjuryZoneMap::ZONES.key?(area) }.uniq
    end

    def target_kcal(client)
      kcal = client.nutrition_plans.where.not(target_kcal: nil).current_first(Date.current).first&.target_kcal
      kcal if Nutrition::BlockTarget::KCAL_RANGE.cover?(kcal)
    end
  end
end
