# frozen_string_literal: true

module Ai
  # Queues an AI generation (NUTRI-055). Authorization happens before
  # (AiGenerationPolicy). Validates the brief, checks the organization's
  # monthly quota (staff/global: none), creates the AiGeneration (queued, the
  # default model) and enqueues AiGenerationJob.
  #
  # `user` is the coach asking; staff pass `admin` (a SupportActor given as
  # `user` is unwrapped to its admin). → Result: `generation` (nil on error),
  # `brief` (an Ai::Brief, with i18n errors for the form) and `error`
  # (nil, :invalid_brief or :quota_exceeded).
  class StartGeneration
    Result = Data.define(:generation, :brief, :error) do
      def success?
        error.nil?
      end
    end

    def self.call(organization:, brief_params:, user: nil, admin: nil)
      new(organization: organization, brief_params: brief_params, user: user, admin: admin).call
    end

    def initialize(organization:, brief_params:, user: nil, admin: nil)
      @organization = organization
      @brief = Brief.new(brief_params)
      @user, @admin = user.is_a?(SupportActor) ? [ nil, user.admin ] : [ user, admin ]
    end

    def call
      return failure(:invalid_brief) unless @brief.valid?

      if Quota.new(@organization).exceeded?
        @brief.errors.add(:base, :quota_exceeded)
        return failure(:quota_exceeded)
      end

      generation = AiGeneration.create!(organization: @organization, user: @user, admin: @admin, kind: @brief.kind,
                                        count: @brief.count, brief: @brief.to_h, model: Config.default_model)
      AiGenerationJob.perform_later(generation.id)
      Result.new(generation: generation, brief: @brief, error: nil)
    end

    private

    def failure(error)
      Result.new(generation: nil, brief: @brief, error: error)
    end
  end
end
