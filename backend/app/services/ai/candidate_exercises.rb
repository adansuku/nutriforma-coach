# frozen_string_literal: true

module Ai
  # Library exercises a training block brief may use (NUTRI-056): the
  # published exercises of the organization's library (global published + its
  # own published) of the brief's sport, of one whose content it shares
  # (Sport.content_keys: gym also takes strength) or of none, minus
  #   - those of a muscle group the brief's injury areas exclude
  #     (Rules::InjuryZoneMap, as rule R11);
  #   - gym exercises when the brief's equipment is `home`.
  # At most LIMIT, by name.
  class CandidateExercises
    LIMIT = 200

    def self.for(organization:, brief:)
      new(organization: organization, brief: brief).call
    end

    def initialize(organization:, brief:)
      @organization = organization
      @brief = brief
    end

    def call
      scope = Exercise.library_for(@organization).published
      scope = scope.where(sport: [ nil, *Sport.content_keys(@brief.sport) ]) if @brief.sport.present?
      if excluded_groups.any?
        scope = scope.where("exercises.muscle_group IS NULL OR LOWER(exercises.muscle_group) NOT IN (?)", excluded_groups)
      end
      scope = scope.where("exercises.equipment IS NULL OR exercises.equipment <> 'gym'") if @brief.equipment == "home"
      scope.order(:name, :id).limit(LIMIT).to_a
    end

    def excluded_groups
      @excluded_groups ||= Rules::InjuryZoneMap.for_areas(@brief.injury_areas)
    end
  end
end
