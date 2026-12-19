# frozen_string_literal: true

module Backoffice
  module Panel
    # Search results of the block editors' pickers (NUTRI-051), rendered on
    # the server into a Turbo Frame (at most LIMIT results):
    #   GET /admin/panel/blocks/picker/exercises?q=&sport=
    #       the organization's exercise library (published global + own, the
    #       same reach Blocks::SaveBlock accepts), optionally of one sport;
    #   GET /admin/panel/blocks/picker/recipes?q=&meal_type=   (NUTRI-052)
    #       the organization's recipe library (Library::RecipesQuery: the
    #       reach Blocks::SaveBlock accepts), optionally fitting a franja;
    #   GET /admin/panel/blocks/picker/blocks?parent_kind=&q=&exclude_id=
    #       the blocks a training week (sessions) or a program (weeks and
    #       programs) can contain, without the block being edited and the
    #       blocks that contain it (they would make a cycle); for a
    #       nutrition_day the saved meals (whose rows are copied) and for a
    #       nutrition_week the saved days (NUTRI-052).
    # Every result carries a <template> with the editor row(s) to insert.
    class BlockPickersController < BaseController
      include BlockEditorForm

      LIMIT = 30
      PARENT_KINDS = %w[training_week training_program nutrition_day nutrition_week].freeze
      # Saved blocks a nutrition editor picks: a day copies a meal's rows.
      NUTRITION_CHILD_KINDS = { "nutrition_day" => "meal", "nutrition_week" => "nutrition_day" }.freeze

      layout false

      def exercises
        authorize context, :index?
        @query = params[:q].to_s.strip
        @sport = Sport.keys.include?(params[:sport].to_s) ? params[:sport].to_s : nil
        @metrics = BlocksHelper.sport_metrics(@sport)
        filters = { q: @query }
        filters[:sport] = @sport if @sport && ActiveModel::Type::Boolean.new.cast(params[:only_sport])
        @exercises = ::Library::ExercisesQuery.new(organization: current_organization, user: panel_actor)
                                              .call(filters).limit(LIMIT).to_a
      end

      def recipes
        authorize context, :index?
        @query = params[:q].to_s.strip
        @meal_type = Meal::TYPES.include?(params[:meal_type].to_s) ? params[:meal_type].to_s : nil
        filters = { q: @query }
        filters[:meal_type] = @meal_type if @meal_type
        @recipes = ::Library::RecipesQuery.new(organization: current_organization, user: panel_actor)
                                          .call(filters).limit(LIMIT).to_a
      end

      def blocks
        authorize context, :index?
        @query = params[:q].to_s.strip
        @parent_kind = PARENT_KINDS.include?(params[:parent_kind]) ? params[:parent_kind] : PARENT_KINDS.first
        child_kinds = NUTRITION_CHILD_KINDS[@parent_kind] || BlockSlot::CHILD_KINDS.fetch(@parent_kind)
        scope = BlocksQuery.new(organization: current_organization, user: panel_actor).call(q: @query, kind: child_kinds)
        excluded = excluded_ids
        scope = scope.where.not(id: excluded) if excluded.any?
        @blocks = scope.limit(LIMIT).to_a
        @counts = BlocksQuery.items_counts(@blocks)
        load_block_lengths(@blocks) if @parent_kind == "training_program"
        @nutrition = Blocks::NutritionQuery.new(@blocks)
        @meal_type = Meal::TYPES.include?(params[:meal_type].to_s) ? params[:meal_type].to_s : nil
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
