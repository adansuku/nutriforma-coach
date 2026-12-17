# frozen_string_literal: true

module Blocks
  # Plan sessions a user may save as a block of an organization (NUTRI-046,
  # `POST .../blocks/from_session`): sessions of the training plans of the
  # organization's clients within the user's `view_clients` reach
  # (CoachClientPolicy::Scope: owner all, coach own, assistant assigned),
  # whatever the link status except `invited` (an archived client's history
  # still counts). A non-member gets nothing. The controller looks the
  # session up here, so one out of reach is a 404.
  module SessionsInReachQuery
    module_function

    def call(user:, organization:)
      Session.joins(:training_plan).where(training_plans: { user_id: client_ids(user: user, organization: organization) })
    end

    # Subquery of the client user ids in reach (shared with
    # Blocks::NutritionPlansInReachQuery).
    def client_ids(user:, organization:)
      CoachClientPolicy::Scope.new(user, CoachClient).resolve
                              .where(organization_id: organization.id)
                              .where.not(status: "invited")
                              .where.not(client_id: nil)
                              .select(:client_id)
    end
  end
end
