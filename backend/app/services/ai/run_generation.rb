# frozen_string_literal: true

module Ai
  # Runs a queued AI generation (NUTRI-055), from AiGenerationJob:
  #   1. running + started_at; the quota is checked again (→ quota_exceeded);
  #   2. one AI call (Ai::Task request), its usage recorded in ai_usages;
  #   3. item kinds: each item validated; the valid ones saved as drafts
  #      (Ai::SaveDraft), the others listed in `rejected` with their reason
  #      codes. Block kinds (NUTRI-056): the plan validated
  #      (Validators::BlockPlan) and saved in one transaction
  #      (Ai::SaveBlockPlan) → `block_id`, `item_ids`, `rejected`, `warnings`;
  #   4. succeeded (all `count` saved; a block without dropped rows) / partial
  #      (some; a block with dropped rows) / failed (none, or an error:
  #      refused, invalid_output, client_error) + finished_at;
  #   5. `generation_done` notice to the coach who asked (none for staff),
  #      with `block_id` for a block.
  # Never leaves a generation running: any unexpected error → failed client_error.
  # A generation that is no longer queued is left as it is (idempotent job).
  class RunGeneration
    def self.call(generation, client: Client.build)
      new(generation, client: client).call
    end

    def initialize(generation, client:)
      @generation = generation
      @client = client
    end

    def call
      return @generation unless claim

      generate
      notify
      @generation
    end

    private

    # queued → running in one conditional UPDATE, so a duplicate job delivery
    # (or a stale in-memory copy) never runs the generation twice.
    def claim
      now = Time.current
      claimed = AiGeneration.where(id: @generation.id, status: "queued")
                            .update_all(status: "running", started_at: now, updated_at: now)
      @generation.reload if claimed == 1
      claimed == 1
    end

    # The quota check sits inside the rescue too: nothing leaves it running.
    def generate
      return finish("failed", "quota_exceeded") if Quota.new(@generation.organization).exceeded?

      task = Task.new(@generation)
      response = @client.generate(task.request)
      record_usage(response.model, response.input_tokens, response.output_tokens)
      @generation.block? ? save_block(task, response.data) : save_items(task, response.data)
    rescue Ai::Error => e
      Rails.logger.info("[Ai::RunGeneration] #{@generation.id}: #{e.code} #{e.message}")
      record_usage(e.model || @generation.model, e.input_tokens, e.output_tokens) if e.billed?
      finish("failed", e.code)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { ai_generation_id: @generation.id })
      finish("failed", "client_error")
    end

    def save_items(task, data)
      ids, rejected = SaveItems.new(@generation, task.validator).call(data["items"])
      finish(status_for(ids.size), ids.empty? ? "invalid_output" : nil, item_ids: ids, rejected: rejected)
    end

    def save_block(task, data)
      plan = task.validator.call(data)
      saved = SaveBlockPlan.new(@generation, task.brief).call(plan)
      finish(plan.rejected.empty? ? "succeeded" : "partial", nil, block_id: saved.block.id, item_ids: saved.item_ids,
                                                                  rejected: plan.rejected, warnings: plan.warnings + saved.warnings)
    end

    def status_for(saved)
      return "failed" if saved.zero?

      saved >= @generation.count ? "succeeded" : "partial"
    end

    def record_usage(model, input_tokens, output_tokens)
      RecordUsage.call(@generation, model: model, input_tokens: input_tokens, output_tokens: output_tokens)
    end

    def finish(status, error_code, **outcome)
      @generation.update!(status: status, error_code: error_code, finished_at: Time.current, **outcome)
    end

    # Drafts ready to review: the new library items, plus the block itself.
    def drafts_count
      @generation.item_ids.size + (@generation.block_id ? 1 : 0)
    end

    # A failed notice never undoes (or re-runs) the finished generation.
    def notify
      return unless @generation.user

      Notify.call(user: @generation.user, kind: "generation_done", dedupe_key: "generation_done:#{@generation.id}",
                  payload: { generation_id: @generation.id, generation_kind: @generation.kind, block_id: @generation.block_id,
                             status: @generation.status, count: drafts_count }.compact)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { ai_generation_id: @generation.id })
    end
  end
end
