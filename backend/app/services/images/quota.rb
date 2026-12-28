# frozen_string_literal: true

module Images
  # Monthly image budget of an organization (NUTRI-058), in USD: what its
  # image generations of the current calendar month cost (queued, running and
  # succeeded, ImageGeneration.monthly_cost_usd) against
  # `organizations.image_monthly_budget_usd`, or the default
  # (Images::Config.monthly_budget_usd). No organization (staff, global
  # catalog) → unlimited. Independent of the AI token quota (Ai::Quota).
  class Quota
    def initialize(organization, now: Time.current)
      @organization = organization
      @now = now
    end

    # USD per image of what will actually run for `style` (0 for the fake
    # provider, which is what runs in test and without keys).
    def self.unit_cost(style, env: ENV)
      Provider.choice(style.provider, env: env).cost_usd(style.model)
    end

    # The quota with the organization's row locked until the surrounding
    # transaction ends, so two generations started at once cannot both take
    # the last of the budget.
    def self.lock(organization)
      new(organization && Organization.lock.find(organization.id))
    end

    def unlimited?
      @organization.nil?
    end

    def limit
      return if unlimited?

      @organization.image_monthly_budget_usd || Config.monthly_budget_usd
    end

    def used
      @used ||= ImageGeneration.monthly_cost_usd(@organization, now: @now)
    end

    def remaining
      unlimited? ? nil : [ limit - used, 0 ].max
    end

    def exceeded?
      !unlimited? && used >= limit
    end

    # Whether `count` more images of `unit_cost` USD each fit in the budget.
    def can_afford?(count, unit_cost:)
      unlimited? || (count * unit_cost) <= remaining
    end

    # How many images of `unit_cost` USD still fit (nil: no limit, for staff
    # or free images).
    def affordable_count(unit_cost)
      return if unlimited? || unit_cost.zero?

      (remaining / unit_cost).floor
    end
  end
end
