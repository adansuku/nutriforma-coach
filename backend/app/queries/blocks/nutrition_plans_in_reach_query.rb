# frozen_string_literal: true

module Blocks
  # Nutrition plans a user may save a day of as a block of an organization
  # (NUTRI-047, `POST .../blocks/from_plan_day`): plans of the organization's
  # clients within the user's `view_clients` reach, the same rule as
  # Blocks::SessionsInReachQuery (owner all, coach own, assistant assigned;
  # any link status except `invited`). A non-member gets nothing. The
  # controller looks the plan up here, so one out of reach is a 404.
  module NutritionPlansInReachQuery
    module_function

    def call(user:, organization:)
      NutritionPlan.where(user_id: SessionsInReachQuery.client_ids(user: user, organization: organization))
    end
  end
end
