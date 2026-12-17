# frozen_string_literal: true

# Calendar fields shared by the training and nutrition plan serializers
# (NUTRI-023). "Today" is Time.zone.today, i.e. the request's X-Time-Zone
# (see V1::BaseController) or the app zone. Dates are ISO "YYYY-MM-DD".
# A legacy plan without starts_on gets nil calendar fields.
class PlanCalendarSerializer
  def self.calendar(plan)
    return nil if plan.starts_on.nil?

    Rules::PlanCalendar.new(starts_on: plan.starts_on, today: Time.zone.today)
  end

  # For list items: no clock involved, so it stays cheap.
  def self.ends_on(plan)
    plan.starts_on && (plan.starts_on + (Rules::PlanCalendar::LENGTH - 1)).iso8601
  end

  # today_day / period / days. `days` defaults to the plain { day, date }
  # entries; training passes its own with rest + session_id.
  def self.detail(calendar, days: calendar&.days)
    {
      today_day: calendar&.today_day,
      period: calendar&.period,
      days: Array(days).map { |d| d.merge(date: d[:date].iso8601) }
    }
  end

  def self.date(calendar, day)
    calendar&.date_for(day)&.iso8601
  end
end
