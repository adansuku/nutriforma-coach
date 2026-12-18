# frozen_string_literal: true

module Images
  # Discards a pending AI image draft of a library item (NUTRI-058). The item
  # keeps its previous image; the draft and its file stay stored. Same actors
  # and errors as Images::Approve (`item_invalid` aside).
  class Discard
    Result = Data.define(:generation, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    def self.call(generation:, actor:)
      new(generation: generation, actor: actor).call
    end

    def initialize(generation:, actor:)
      @generation = generation
      @actor = actor
    end

    def call
      item = @generation.sample
      return failure(:item_not_found) unless @generation.item? && item
      return failure(:forbidden) unless Access.can_review?(@actor, item)

      error = nil
      @generation.with_lock do
        if @generation.review_status == "pending"
          @generation.update!(review_status: "discarded", reviewed_at: Time.current)
        else
          error = :not_reviewable
        end
      end
      error ? failure(error) : Result.new(generation: @generation, error: nil)
    end

    private

    def failure(error)
      Result.new(generation: @generation, error: error)
    end
  end
end
