# frozen_string_literal: true

module Blocks
  # Saves a client's plan session as a training_session block of the
  # organization (NUTRI-046). The caller finds the session through
  # Blocks::SessionsInReachQuery (out of reach → 404) and authorizes the
  # creation before. The block gets:
  #   - name, description, tags, status from `attributes`;
  #   - sport: `attributes[:sport]`, else the client's profile sport;
  #   - session_type: the session's `type` when the sport's vocabulary has
  #     it (a `rest` or `mixed` session has none);
  #   - one exercise per session exercise, in its order, with sets, reps
  #     and rest_seconds, and `rpe` as `metrics.rpe` when the sport allows it;
  #   - allow_substitutions from `attributes`, else the session's;
  #   - source "plan" and `source_session_id`.
  # Goes through Blocks::SaveBlock.create, so its rules and errors apply (an
  # exercise no longer in the organization's library → 422).
  class SaveFromSession
    ATTRIBUTES = %i[name description tags status sport allow_substitutions].freeze

    def self.call(organization:, user:, session:, attributes:)
      new(organization: organization, user: user, session: session, attributes: attributes).call
    end

    def initialize(organization:, user:, session:, attributes:)
      @organization = organization
      @user = user
      @session = session
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
    end

    def call
      sport = @attributes[:sport].presence || client_sport
      attributes = { allow_substitutions: @session.allow_substitutions }
                   .merge(@attributes, kind: "training_session", sport: sport, session_type: session_type_for(sport))
      SaveBlock.create(organization: @organization, user: @user, attributes: attributes,
                       exercises: exercise_rows(sport), source: "plan", source_session_id: @session.id)
    end

    private

    def client_sport
      @session.training_plan.user.profile&.sport
    end

    def session_type_for(sport)
      @session.type if Sport.session_types_for(sport).include?(@session.type)
    end

    def exercise_rows(sport)
      rpe_allowed = Sport.metrics_for(sport).include?("rpe")
      @session.session_exercises.map do |row|
        metrics = rpe_allowed && !row.rpe.nil? ? { "rpe" => row.rpe } : {}
        { exercise_id: row.exercise_id, sets: row.sets, reps: row.reps, rest_seconds: row.rest_seconds,
          metrics: metrics }
      end
    end
  end
end
