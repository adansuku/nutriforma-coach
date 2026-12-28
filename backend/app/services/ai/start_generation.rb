# frozen_string_literal: true

module Ai
  # Queues an AI generation (NUTRI-055, block kinds NUTRI-056). Authorization
  # happens before (AiGenerationPolicy). Validates the brief, checks the
  # organization's monthly quota (staff/global: none), creates the
  # AiGeneration (queued, Config.model_for its kind) and enqueues
  # AiGenerationJob.
  #
  # Block kinds need an organization (blocks are never global → `kind`
  # error). With a `client_id`, the client's facts (Ai::ClientFacts, within
  # the actor's reach, else a `client_id` error) are merged into the stored
  # brief.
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
      @actor = user
      @user, @admin = user.is_a?(SupportActor) ? [ nil, user.admin ] : [ user, admin ]
    end

    def call
      return failure(:invalid_brief) unless @brief.valid? && block_brief_ok?

      if Quota.new(@organization).exceeded?
        @brief.errors.add(:base, :quota_exceeded)
        return failure(:quota_exceeded)
      end

      generation = AiGeneration.create!(organization: @organization, user: @user, admin: @admin, kind: @brief.kind,
                                        count: @brief.count, brief: @brief.to_h, model: Config.model_for(@brief.kind))
      AiGenerationJob.perform_later(generation.id)
      Result.new(generation: generation, brief: @brief, error: nil)
    end

    private

    # Block kinds: an organization, and the client's facts merged in.
    def block_brief_ok?
      return true unless @brief.block?
      return add_error(:kind, :organization_only) if @organization.nil?
      return true if @brief.client_id.blank?

      facts = ClientFacts.find(organization: @organization, actor: @actor, client_id: @brief.client_id)
      return add_error(:client_id, :not_found) unless facts

      @brief = facts.merge_into(@brief)
      @brief.valid?
    end

    def add_error(attribute, error)
      @brief.errors.add(attribute, error)
      false
    end

    def failure(error)
      Result.new(generation: nil, brief: @brief, error: error)
    end
  end
end
