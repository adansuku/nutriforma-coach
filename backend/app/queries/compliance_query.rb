# frozen_string_literal: true

# Streak and weekly compliance of a user for the last 8 ISO weeks up to
# today (NUTRI-025). Loads plans, non-rest sessions, meals and Completion
# rows in a fixed number of queries and hands per-date facts to
# Rules::Compliance. An item's date is its plan's starts_on + day - 1; when
# plans of the same kind overlap, the latest starts_on (then created_at)
# covers the date, as in ClientCalendarGrid. Completions of items that no
# longer exist are ignored (they match no loaded item).
class ComplianceQuery
  PLAN_DAYS = 7

  def initialize(user, today: Time.zone.today)
    @user = user
    @today = today
  end

  def call
    Rules::Compliance.new(facts: facts, today: @today).call
  end

  private

  def rule
    @rule ||= Rules::Compliance.new(facts: [], today: @today)
  end

  def from = rule.window_start
  def to = @today - (@today.cwday - 1) + 6

  def facts
    sessions = dated(training_plans, Session, :training_plan_id).reject { |_, s| s.type == "rest" }
    meals = dated(nutrition_plans, Meal, :nutrition_plan_id)
    done = completed_ids(sessions, meals)
    sessions_by_date = sessions.group_by(&:first)
    meals_by_date = meals.group_by(&:first)
    (sessions_by_date.keys | meals_by_date.keys).map do |date|
      day_sessions = (sessions_by_date[date] || []).map(&:last)
      day_meals = (meals_by_date[date] || []).map(&:last)
      { date: date,
        sessions_planned: day_sessions.size, sessions_done: day_sessions.count { |s| done.include?(s.id) },
        meals_planned: day_meals.size, meals_done: day_meals.count { |m| done.include?(m.id) } }
    end
  end

  def training_plans = plans(TrainingPlan)
  def nutrition_plans = plans(NutritionPlan)

  def plans(klass)
    klass.where(user_id: @user.id).where.not(starts_on: nil)
         .where(starts_on: (from - (PLAN_DAYS - 1))..to).select(:id, :starts_on, :created_at).to_a
  end

  # [[date, item]] of the items whose plan covers their date in the window.
  def dated(plans, klass, foreign_key)
    by_id = plans.index_by(&:id)
    return [] if by_id.empty?

    klass.where(foreign_key => by_id.keys).filter_map do |item|
      next unless item.day

      date = by_id[item.public_send(foreign_key)].starts_on + (item.day - 1)
      [ date, item ] if date.between?(from, to) && covering_plan(plans, date)&.id == item.public_send(foreign_key)
    end
  end

  def covering_plan(plans, date)
    plans.select { |p| date.between?(p.starts_on, p.starts_on + PLAN_DAYS - 1) }
         .max_by { |p| [ p.starts_on, p.created_at ] }
  end

  # Only completions whose kind matches the item type count.
  def completed_ids(sessions, meals)
    session_ids = sessions.map { |_, item| item.id }
    meal_ids = meals.map { |_, item| item.id }
    return Set.new if session_ids.empty? && meal_ids.empty?

    scope = Completion.where(user_id: @user.id)
    scope.where(kind: "session", entity_id: session_ids)
         .or(scope.where(kind: "meal", entity_id: meal_ids))
         .pluck(:entity_id).to_set
  end
end
