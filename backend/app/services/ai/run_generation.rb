# frozen_string_literal: true

module Ai
  # Runs a queued AI generation (NUTRI-055), from AiGenerationJob:
  #   1. running + started_at; the quota is checked again (→ quota_exceeded);
  #   2. one AI call (Ai::Task request), its usage recorded in ai_usages;
  #   3. each item validated; the valid ones saved as drafts (Ai::SaveDraft),
  #      the others listed in `rejected` with their reason codes;
  #   4. succeeded (all `count` saved) / partial (some) / failed (none, or an
  #      error: refused, invalid_output, client_error) + finished_at;
  #   5. `generation_done` notice to the coach who asked (none for staff).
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
      ids, rejected = SaveItems.new(@generation, task.validator).call(response.data["items"])
      finish(status_for(ids.size), ids.empty? ? "invalid_output" : nil, item_ids: ids, rejected: rejected)
    rescue Ai::Error => e
      record_usage(e.model || @generation.model, e.input_tokens, e.output_tokens) if e.billed?
      finish("failed", e.code)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { ai_generation_id: @generation.id })
      finish("failed", "client_error")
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

    # A failed notice never undoes (or re-runs) the finished generation.
    def notify
      return unless @generation.user

      Notify.call(user: @generation.user, kind: "generation_done", dedupe_key: "generation_done:#{@generation.id}",
                  payload: { generation_id: @generation.id, generation_kind: @generation.kind,
                             status: @generation.status, count: @generation.item_ids.size })
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { ai_generation_id: @generation.id })
    end
  end
end
