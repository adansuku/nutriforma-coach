# frozen_string_literal: true

# NUTRI-048: builders for the calendar service specs (blocks of an
# organization and an active client) and a dump of a user's plan rows to
# compare the database before and after an operation.
module CalendarHelpers
  def session_block(organization, name: "Sesión", exercises: 2, **attributes)
    block = create(:block, organization: organization, name: name, **attributes)
    Array.new(exercises) do |index|
      create(:block_exercise, block: block, exercise: create(:exercise), position: index, sets: 3 + index,
                              reps: "8", rest_seconds: 60, intensity: "RPE 8", notes: "n#{index}",
                              duration_seconds: 30, distance_m: 100, rounds: 2, metrics: { "rpe" => 8 })
    end
    block
  end

  # days: { day_offset => block or [blocks] }
  def composite_block(organization, kind, days, **attributes)
    parent = create(:block, organization: organization, kind: kind, **attributes)
    days.each do |offset, children|
      Array(children).each_with_index do |child, position|
        create(:block_slot, parent_block: parent, child_block: child, day_offset: offset, position: position)
      end
    end
    parent
  end

  def training_week(organization, days, **attributes)
    composite_block(organization, "training_week", days, **attributes)
  end

  def training_program(organization, weeks, **attributes)
    composite_block(organization, "training_program", weeks.each_with_index.to_h { |week, i| [ i * 7, week ] }, **attributes)
  end

  # rows: [{ recipe:, meal_type:, servings:, time:, notes: }]
  def recipe_block(organization, kind, rows, **attributes)
    block = create(:block, organization: organization, kind: kind, **attributes)
    rows.each_with_index do |row, position|
      create(:block_recipe, block: block, position: position, servings: 1.0, meal_type: nil, **row)
    end
    block
  end

  def plan_rows(user)
    sessions = Session.joins(:training_plan).where(training_plans: { user_id: user.id })
    meals = Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: user.id })
    { training_plans: TrainingPlan.where(user_id: user.id), sessions: sessions,
      session_exercises: SessionExercise.where(session_id: sessions.select(:id)),
      nutrition_plans: NutritionPlan.where(user_id: user.id), meals: meals }
      .transform_values { |scope| scope.order(:id).map(&:attributes) }
  end

  def dated_sessions(user)
    Session.joins(:training_plan).where(training_plans: { user_id: user.id })
           .order(Arel.sql("training_plans.starts_on + (sessions.day - 1)"), :position)
           .pluck(Arel.sql("training_plans.starts_on + (sessions.day - 1)"), :name)
  end
end

RSpec.configure do |config|
  config.include CalendarHelpers,
                 file_path: %r{spec/(services/calendar|requests/v1/(client_calendar|athlete_coach_plans)|requests/backoffice/panel/client_calendar)}
end
