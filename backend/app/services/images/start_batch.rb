# frozen_string_literal: true

module Images
  # Queues AI images for the items of a library that have none (NUTRI-058):
  # a batch action of the library list. Every result is a pending draft
  # (Images::StartItem) and no item changes until approved.
  #
  # Candidates: the organization's own items of `kind` ("recipe" | "exercise";
  # staff, with a nil organization, the global catalog) from `scope` (the
  # list's current filters, default all) and/or restricted to `ids`, with no
  # `image_url`, no unfinished generation and no pending draft. An assistant
  # only gets drafts (Images::Access). At most CAP per batch; the monthly image
  # budget (Images::Quota) stops the batch when it runs out.
  #
  # `estimate` previews it (what the confirmation shows) without queuing.
  # `call` → Result: `batch_id`, `generations`, `queued`, and the counts that
  # were left out: `skipped_quota`, `skipped_busy` (a generation started
  # meanwhile) and `capped` (beyond CAP, run again for the rest); `error` is
  # nil, `forbidden`, `invalid_kind`, `no_style`, or `quota_exceeded` (the
  # budget allowed none) and `error_message`.
  class StartBatch
    CAP = 50

    Result = Data.define(:batch_id, :generations, :queued, :skipped_quota, :skipped_busy, :capped, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    # style, candidates (all items without image and not busy), will_queue
    # (after CAP and the budget), capped and skipped_quota, unit_cost_usd and
    # estimated_cost_usd of will_queue, remaining_budget_usd (nil: unlimited).
    Estimate = Data.define(:style, :candidates, :will_queue, :capped, :skipped_quota, :unit_cost_usd,
                           :estimated_cost_usd, :remaining_budget_usd, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    def self.call(organization:, kind:, actor:, scope: nil, ids: nil, env: ENV)
      new(organization: organization, kind: kind, actor: actor, scope: scope, ids: ids, env: env).call
    end

    def self.estimate(organization:, kind:, actor:, scope: nil, ids: nil, env: ENV)
      new(organization: organization, kind: kind, actor: actor, scope: scope, ids: ids, env: env).estimate
    end

    def initialize(organization:, kind:, actor:, scope: nil, ids: nil, env: ENV)
      @organization = organization
      @kind = kind.to_s
      @actor = actor
      @scope = scope
      @ids = ids
      @env = env
    end

    def estimate
      error = precondition_error
      return empty_estimate(error) if error

      style = ImageStyle.effective_for(@organization, @kind)
      return empty_estimate(:no_style) unless style

      plan = plan_for(style)
      Estimate.new(style: style, candidates: plan[:total], will_queue: plan[:queue].size, capped: plan[:capped],
                   skipped_quota: plan[:skipped_quota], unit_cost_usd: plan[:unit_cost],
                   estimated_cost_usd: plan[:queue].size * plan[:unit_cost],
                   remaining_budget_usd: plan[:quota].remaining, error: nil)
    end

    def call
      error = precondition_error
      return failure(error) if error

      style = ImageStyle.effective_for(@organization, @kind)
      return failure(:no_style) unless style

      plan = plan_for(style)
      if plan[:queue].empty? && plan[:skipped_quota].positive?
        return failure(:quota_exceeded, capped: plan[:capped], skipped_quota: plan[:skipped_quota])
      end

      run(style, plan)
    end

    private

    def run(style, plan)
      batch_id = SecureRandom.uuid
      generations = []
      skipped_quota = plan[:skipped_quota]
      skipped_busy = 0
      plan[:queue].each_with_index do |item, index|
        result = StartItem.call(item: item, actor: @actor, style: style, batch_id: batch_id, env: @env)
        if result.success?
          generations << result.generation
        elsif result.error == :quota_exceeded
          skipped_quota += plan[:queue].size - index
          break
        else
          skipped_busy += 1
        end
      end
      Result.new(batch_id: batch_id, generations: generations, queued: generations.size, skipped_quota: skipped_quota,
                 skipped_busy: skipped_busy, capped: plan[:capped], error: nil)
    end

    def precondition_error
      return :invalid_kind unless ImageStyle::ITEM_KINDS.include?(@kind)

      :forbidden unless Access.generate_reach(@actor, @organization)
    end

    # The items to queue (capped, within budget) and the counts left out.
    def plan_for(style)
      candidates = candidates_scope
      total = candidates.count
      limited = candidates.order(:created_at, :id).limit(CAP).to_a
      unit_cost = Quota.unit_cost(style, env: @env)
      quota = Quota.new(@organization)
      affordable = quota.affordable_count(unit_cost)
      queue = affordable ? limited.first(affordable) : limited
      { total: total, queue: queue, capped: [ total - CAP, 0 ].max, skipped_quota: limited.size - queue.size,
        unit_cost: unit_cost, quota: quota }
    end

    def candidates_scope
      model = @kind == "recipe" ? Recipe : Exercise
      items = (@scope || model.all).where(organization_id: @organization&.id)
      items = items.where(id: @ids) unless @ids.nil?
      items = items.where(status: "draft") if Access.generate_reach(@actor, @organization) == :draft
      items.where(image_url: [ nil, "" ]).where.not(id: busy_item_ids(model))
    end

    # Items with a generation in flight or a draft waiting for review.
    def busy_item_ids(model)
      ImageGeneration.for_items.where(sample_type: model.name)
                     .where("status IN ('queued', 'running') OR review_status = 'pending'").select(:sample_id)
    end

    def empty_estimate(error)
      Estimate.new(style: nil, candidates: 0, will_queue: 0, capped: 0, skipped_quota: 0, unit_cost_usd: 0,
                   estimated_cost_usd: 0, remaining_budget_usd: nil, error: error)
    end

    def failure(error, capped: 0, skipped_quota: 0)
      Result.new(batch_id: nil, generations: [], queued: 0, skipped_quota: skipped_quota, skipped_busy: 0,
                 capped: capped, error: error)
    end
  end
end
