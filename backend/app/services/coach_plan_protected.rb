# frozen_string_literal: true

# Raised by GenerateTrainingPlan / GenerateNutritionPlan (NUTRI-048) when the
# plan of the target week was not written by the engine (`origin` coach or
# block): the engine never overwrites a coach's plan, nor its completed rows.
# Nothing is touched before it is raised. RegenerateWeeklyPlansJob skips
# that plan (and logs it); POST …/generate answers 409.
class CoachPlanProtected < StandardError
  attr_reader :plan

  def initialize(plan)
    @plan = plan
    super(I18n.t("errors.coach_plan_protected"))
  end
end
