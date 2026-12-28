# frozen_string_literal: true

# The days of a client's calendar page in the coach panel (NUTRI-053), from
# a ClientCalendarQuery: every date of the range with its sessions and
# meals (filtered by kind), the day's kcal and its deviation from the
# nutrition plan covering that date.
#
#   days        → [Day] for query.from..query.to
#   day(date)   → the Day of a date (nil outside the range)
#   counts      → { sessions:, completed:, meals: } of the visible items
#   empty?      → nothing visible in the whole range
#
# A meal's kcal = recipe kcal per serving × servings (nil servings count as
# 1, as DayIntakeQuery); nil when the recipe has no kcal. A day's kcal is the
# sum of its meals (nil without meals; `kcal_complete` false when a recipe
# lacks kcal). The deviation (Nutrition::TargetDeviation, provisional bands)
# needs meals and a covering plan (the latest whose 7 days include the
# date) with `target_kcal`.
class ClientCalendarGrid
  FILTERS = %w[all training nutrition].freeze
  PLAN_DAYS = 7

  Day = Data.define(:date, :sessions, :meals, :kcal, :kcal_complete, :deviation) do
    def empty? = sessions.empty? && meals.empty?
  end
  SessionItem = Data.define(:record, :completed, :feedback) do
    def exercise_count = record.session_exercises.size
    def skipped? = !completed && feedback&.skipped == true
    def rpe = (feedback&.rpe if completed)
    def comment? = feedback&.comment.present?
  end
  MealItem = Data.define(:record, :completed, :time, :kcal)

  def self.filter(value)
    FILTERS.include?(value.to_s) ? value.to_s : FILTERS.first
  end

  def initialize(query, filter: "all")
    @query = query
    @filter = self.class.filter(filter)
  end

  def days
    @days ||= (@query.from..@query.to).map { |date| build_day(date) }
  end

  def day(date)
    days.find { |day| day.date == date }
  end

  def counts
    sessions = days.flat_map(&:sessions)
    { sessions: sessions.size, completed: (sessions + days.flat_map(&:meals)).count(&:completed),
      meals: days.sum { |day| day.meals.size } }
  end

  def empty?
    days.all?(&:empty?)
  end

  private

  def build_day(date)
    sessions = @filter == "nutrition" ? [] : sessions_by_date.fetch(date, []).map do |s|
      SessionItem.new(s, completed?(s), @query.feedbacks[s.id])
    end
    meals = @filter == "training" ? [] : meals_on(date)
    kcal = meals.empty? ? nil : meals.sum { |meal| meal.kcal.to_f }.round
    Day.new(date: date, sessions: sessions, meals: meals, kcal: kcal, kcal_complete: meals.none? { |m| m.kcal.nil? },
            deviation: kcal && deviation(date, kcal))
  end

  def meals_on(date)
    items = meals_by_date.fetch(date, []).map do |meal|
      kcal = meal.recipe.kcal && (meal.recipe.kcal * (meal.servings || 1.0))
      MealItem.new(meal, completed?(meal), meal.time || meal_times[meal.type], kcal)
    end
    items.sort_by.with_index { |item, index| [ item.time || "99:99", item.record.position, index ] }
  end

  def deviation(date, kcal)
    target = covering_plan(date)&.target_kcal
    target && Nutrition::TargetDeviation.call(actual: { kcal: kcal }, target: { kcal: target })[:kcal]
  end

  def covering_plan(date)
    nutrition_plans.select { |plan| plan.starts_on <= date && date < plan.starts_on + PLAN_DAYS }
                   .max_by { |plan| [ plan.starts_on, plan.created_at ] }
  end

  def nutrition_plans
    @nutrition_plans ||= @query.client.nutrition_plans
                               .where(starts_on: (@query.from - (PLAN_DAYS - 1))..@query.to).to_a
  end

  def sessions_by_date = @sessions_by_date ||= @query.sessions.group_by { |s| s.read_attribute("on_date") }
  def meals_by_date = @meals_by_date ||= @query.meals.group_by { |m| m.read_attribute("on_date") }
  def meal_times = @meal_times ||= @query.client.profile&.resolved_meal_times || Meal::DEFAULT_TIMES
  def completed?(item) = @query.completed.include?(item.id)
end
