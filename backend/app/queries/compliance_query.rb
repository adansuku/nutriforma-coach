# frozen_string_literal: true

# Streak and weekly compliance of a user for the last 8 ISO weeks up to
# today (NUTRI-025). Loads plans, sessions, meals and Completion rows in a
# fixed number of queries and hands per-date facts to Rules::Compliance. An
# item's date is its plan's starts_on + day - 1; when plans of the same kind
# overlap, the latest starts_on (then created_at) covers the date, as in
# ClientCalendarGrid.
#
# A profile or injury change regenerates the current week in place: its
# sessions and meals are deleted and recreated, and the Completion rows keep
# pointing to the old ids. Those still count for their plan and day (as in
# Completion.workout_days), so editing the profile never erases a streak.
# Completions of a deleted plan are ignored.
#
# Only when the window has no missed day are older facts loaded (up to
# Rules::Compliance::STREAK_DAYS), to count a streak longer than the window.
class ComplianceQuery
  PLAN_DAYS = 7

  def initialize(user, today: Time.zone.today)
    @user = user
    @today = today
  end

  def call
    rule = rule_since(Rules::Compliance.new(facts: [], today: @today).window_start)
    rule = rule_since(rule.streak_start) if rule.streak_beyond_window?
    rule.call
  end

  private

  def rule_since(from)
    Rules::Compliance.new(facts: facts(from..week_end), today: @today)
  end

  def week_end = @today - (@today.cwday - 1) + 6

  def facts(range)
    sessions = counts_by_date(TrainingPlan, Session, :training_plan_id, "session", range)
    meals = counts_by_date(NutritionPlan, Meal, :nutrition_plan_id, "meal", range)
    (sessions.keys | meals.keys).map do |date|
      sessions_planned, sessions_done = sessions.fetch(date, [ 0, 0 ])
      meals_planned, meals_done = meals.fetch(date, [ 0, 0 ])
      { date: date, sessions_planned: sessions_planned, sessions_done: sessions_done,
        meals_planned: meals_planned, meals_done: meals_done }
    end
  end

  # { date => [planned, done] } of one kind of item.
  def counts_by_date(plan_class, item_class, foreign_key, kind, range)
    covering = covering_plans(plan_class, range)
    plan_ids = covering.values.map(&:first).uniq
    return {} if plan_ids.empty?

    items = item_class.where(foreign_key => plan_ids).pluck(:id, foreign_key, :day, :type)
    live_ids = items.to_set(&:first)
    completions = completions_of(kind, plan_ids, live_ids)
    done_ids = completions.to_set(&:first)
    planned = items.reject { |item| item.last == "rest" }.group_by { |_, plan_id, day, _| [ plan_id, day ] }
    replaced = completions.reject { |entity_id, _, _| live_ids.include?(entity_id) }
                          .group_by { |_, plan_id, day| [ plan_id, day ] }

    covering.to_h do |date, (plan_id, starts_on)|
      key = [ plan_id, (date - starts_on).to_i + 1 ]
      [ date, day_counts(planned.fetch(key, []).map(&:first), done_ids, replaced.fetch(key, []).size) ]
    end
  end

  # By plan (items a regeneration replaced) and by item (one whose plan
  # changed after it was marked, when the coach undoes a move).
  def completions_of(kind, plan_ids, item_ids)
    scope = Completion.where(user_id: @user.id, kind: kind)
    scope.where(plan_id: plan_ids).or(scope.where(entity_id: item_ids.to_a)).pluck(:entity_id, :plan_id, :day)
  end

  # `replaced`: completions of items a regeneration deleted. The larger count
  # wins instead of the sum: the user may mark the recreated item again.
  def day_counts(ids, done_ids, replaced)
    done = [ ids.count { |id| done_ids.include?(id) }, replaced ].max
    [ [ ids.size, done ].max, done ]
  end

  # { date => [plan id, starts_on] } of the plan covering each date of the
  # range: later plans overwrite the dates they share with earlier ones.
  def covering_plans(plan_class, range)
    plan_class.where(user_id: @user.id, starts_on: (range.begin - (PLAN_DAYS - 1))..range.end)
              .order(:starts_on, :created_at).pluck(:id, :starts_on)
              .each_with_object({}) do |(id, starts_on), covering|
      PLAN_DAYS.times do |offset|
        date = starts_on + offset
        covering[date] = [ id, starts_on ] if range.cover?(date)
      end
    end
  end
end
