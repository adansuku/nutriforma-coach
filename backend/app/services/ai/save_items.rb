# frozen_string_literal: true

module Ai
  # Validates the items of an AI answer and saves the valid ones as drafts
  # (NUTRI-055), each in its own transaction (Ai::SaveDraft): one bad item
  # never discards the others. Items beyond the generation's `count` are
  # ignored. → [item_ids, rejected], rejected = [{ "index", "name", "reasons" }].
  class SaveItems
    def initialize(generation, validator)
      @generation = generation
      @validator = validator
      @save_draft = SaveDraft.new(generation)
    end

    def call(items)
      raise InvalidOutputError, "no items" unless items.is_a?(Array)

      ids = []
      rejected = []
      items.first(@generation.count).each_with_index do |item, index|
        outcome = @validator.call(item)
        reasons = outcome.valid? ? save(outcome, ids) : outcome.reasons
        rejected << { "index" => index, "name" => outcome.attributes[:name], "reasons" => reasons } if reasons.any?
      end
      [ ids, rejected ]
    end

    private

    # [] when saved; the model's own errors as reason `invalid_record` otherwise.
    def save(outcome, ids)
      ids << @save_draft.call(outcome).id
      []
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.info("[Ai::SaveItems] #{@generation.id}: #{e.record.errors.full_messages.to_sentence}")
      [ "invalid_record" ]
    end
  end
end
