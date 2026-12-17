# frozen_string_literal: true

# A client's file for the coach (NUTRI-050, docs/03-api →
# GET /organizations/:org/clients/:id/overview) from a ClientOverviewQuery.
# Reuses the athlete-side serializers, so each block has the same shape as
# the client's own endpoint (/profiles/me, /profiles/goals, /checkins…).
class ClientOverviewSerializer
  PLAN_FIELDS = %i[id origin starts_on ends_on].freeze

  def self.call(link, query)
    {
      client: CoachClientSerializer.call(link),
      profile: query.profile && ProfileSerializer.call(query.profile),
      goals: query.goals.map { |goal| GoalSerializer.call(goal) },
      injuries: query.injuries.map { |injury| InjurySerializer.call(injury) },
      checkins: query.checkins.map { |checkin| CheckinSerializer.call(checkin) },
      progress: query.progress,
      plans: {
        training: query.training_plan && TrainingPlanSerializer.list(query.training_plan).slice(*PLAN_FIELDS),
        nutrition: query.nutrition_plan &&
          NutritionPlanSerializer.list(query.nutrition_plan).slice(*PLAN_FIELDS, :target_kcal)
      }
    }
  end
end
