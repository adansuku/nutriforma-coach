# frozen_string_literal: true

module Backoffice
  module Panel
    # Search results of the block editors' pickers (NUTRI-051), rendered on
    # the server into a Turbo Frame (at most LIMIT results):
    #   GET /admin/panel/blocks/picker/exercises?q=&sport=
    #       the organization's exercise library (published global + own, the
    #       same reach Blocks::SaveBlock accepts), optionally of one sport;
    #   GET /admin/panel/blocks/picker/blocks?parent_kind=&q=&exclude_id=
    #       the blocks a week (sessions) or a program (weeks and programs)
    #       can contain, without the block being edited and the blocks that
    #       contain it (they would make a cycle).
    # Every result carries a <template> with the editor row to insert.
    class BlockPickersController < BaseController
      include BlockEditorForm

      LIMIT = 30
      PARENT_KINDS = %w[training_week training_program].freeze

      layout false

      def exercises
        authorize context, :index?
        @query = params[:q].to_s.strip
        @sport = Sport.keys.include?(params[:sport].to_s) ? params[:sport].to_s : nil
        @metrics = BlocksHelper.sport_metrics(@sport)
        filters = { q: @query }
        filters[:sport] = @sport if @sport && ActiveModel::Type::Boolean.new.cast(params[:only_sport])
        @exercises = ::Library::ExercisesQuery.new(organization: current_organization, user: current_coach)
                                              .call(filters).limit(LIMIT).to_a
      end

      def blocks
        authorize context, :index?
        @query = params[:q].to_s.strip
        @parent_kind = PARENT_KINDS.include?(params[:parent_kind]) ? params[:parent_kind] : PARENT_KINDS.first
        scope = BlocksQuery.new(organization: current_organization, user: current_coach)
                           .call(q: @query, kind: BlockSlot::CHILD_KINDS.fetch(@parent_kind))
        excluded = excluded_ids
        scope = scope.where.not(id: excluded) if excluded.any?
        @blocks = scope.limit(LIMIT).to_a
        @counts = BlocksQuery.items_counts(@blocks)
      end

      private

      def excluded_ids
        own = Block.where(organization_id: current_organization.id, id: params[:exclude_id].to_s).pick(:id)
        return [] unless own

        [ own, *Blocks::AncestryQuery.new(own).ids ]
      end
    end
  end
end
