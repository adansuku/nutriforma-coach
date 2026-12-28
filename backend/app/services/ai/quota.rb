# frozen_string_literal: true

module Ai
  # Monthly AI token quota of an organization (NUTRI-055): input + output
  # tokens of its `ai_usages` in the current calendar month against
  # `organizations.ai_monthly_token_limit`, or the default (Ai::Config).
  # No organization (staff, global content) → unlimited.
  class Quota
    def initialize(organization, now: Time.current)
      @organization = organization
      @now = now
    end

    def unlimited?
      @organization.nil?
    end

    def limit
      return if unlimited?

      @organization.ai_monthly_token_limit || Config.monthly_token_limit
    end

    def used
      @used ||= AiUsage.where(organization_id: @organization&.id).in_month(@now).total_tokens
    end

    def remaining
      unlimited? ? nil : [ limit - used, 0 ].max
    end

    def exceeded?
      !unlimited? && used >= limit
    end
  end
end
