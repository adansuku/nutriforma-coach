# frozen_string_literal: true

module V1
  # Schedule preview of a block (NUTRI-046):
  #   GET /v1/organizations/:organization_id/blocks/:id/schedule
  # → { block_id, length_days, days: [{ day_offset, sessions: [{ position, block }] }] }
  # Days without sessions are omitted. Same reach as showing the block.
  # Training blocks only: a nutrition block is 422 (NUTRI-047).
  class BlockSchedulesController < BaseController
    include OrganizationBlocks

    def show
      authorize context(block), :show?
      return render_not_supported if block.nutrition?

      schedule = Blocks::Schedule.new(Blocks::TreeQuery.call(block))
      entries = schedule.entries
      sessions = Block.where(id: entries.map { |entry| entry[:session_block_id] }.uniq).index_by(&:id)
      render json: BlockSerializer.schedule(block, length_days: schedule.length_days, entries: entries, blocks: sessions,
                                                   counts: BlocksQuery.items_counts(sessions.values)), status: :ok
    rescue Blocks::Schedule::TooDeep
      render json: { error: I18n.t("errors.blocks.too_deep") }, status: :unprocessable_content
    end

    private

    def render_not_supported
      render json: { error: I18n.t("errors.blocks.not_supported") }, status: :unprocessable_content
    end
  end
end
