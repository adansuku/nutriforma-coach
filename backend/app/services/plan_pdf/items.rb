# frozen_string_literal: true

module PlanPdf
  # The client's sessions and meals a PDF prints (NUTRI-039), after the
  # overlap rule (CoveringPlans). Four queries at most whatever the range;
  # `any?` is the cheap check before a file is queued or rendered.
  class Items
    attr_reader :client, :request

    def initialize(client:, request:)
      @client = client
      @request = request
    end

    def sessions
      @sessions ||= request.training? ? visible(:sessions_between, training_plans, :training_plan_id) : []
    end

    def meals
      @meals ||= request.nutrition? ? visible(:meals_between, nutrition_plans, :nutrition_plan_id) : []
    end

    # Something to do or to eat: a week of rest alone is not worth a file.
    def any?
      sessions.any? { |session| session.type != "rest" } || meals.any?
    end

    def training_plans
      @training_plans ||= covering(client.training_plans)
    end

    def nutrition_plans
      @nutrition_plans ||= covering(client.nutrition_plans)
    end

    private

    def visible(finder, plans, plan_key)
      Calendar::DatedItems.public_send(finder, client, request.from, request.to)
                          .reject { |item| plans.superseded?(item, item.public_send(plan_key)) }
    end

    def covering(plans)
      CoveringPlans.new(plans, from: request.from, to: request.to)
    end
  end
end
