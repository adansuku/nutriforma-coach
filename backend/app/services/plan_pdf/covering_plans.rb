# frozen_string_literal: true

module PlanPdf
  # The plan of one kind that covers each date of a range (NUTRI-039). Plans
  # of 7 days may overlap: the latest starts_on wins, then created_at, as in
  # ComplianceQuery and ClientCalendarGrid.
  class CoveringPlans
    def initialize(plans, from:, to:)
      length = Rules::PlanCalendar::LENGTH
      @by_date = {}
      plans.where(starts_on: (from - (length - 1))..to).order(:starts_on, :created_at).each do |plan|
        length.times { |offset| @by_date[plan.starts_on + offset] = plan }
      end
    end

    def on(date)
      @by_date[date]
    end

    # Any of them, nil when there is none.
    def any
      @by_date.each_value.first
    end

    # An engine item of a plan that another one covers on that date is stale:
    # the athlete follows the newer plan. What a coach wrote is never hidden.
    def superseded?(item, plan_id)
      covering = on(item.read_attribute("on_date"))
      item.origin == "engine" && covering.present? && covering.id != plan_id
    end
  end
end
