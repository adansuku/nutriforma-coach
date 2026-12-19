# frozen_string_literal: true

module Backoffice
  module Panel
    # «Plantillas de Nutriforma», the third tab of the library (NUTRI-114):
    # the published global blocks, read-only, to preview and copy.
    #   GET  /admin/panel/library/templates?q=&sport=&kind=   list by sport (search + filters, Turbo Frame)
    #   GET  /admin/panel/library/templates/:id               preview
    #   POST /admin/panel/library/templates/:id/duplicate     Blocks::DuplicateBlock (deep) → the copy's editor
    # Scope first (a retired template or an organization's block → 404), then
    # authorize with LibraryItemPolicy (→ 403 page).
    class LibraryTemplatesController < BaseController
      FILTERS = %i[q sport kind].freeze

      def index
        authorize context, :index?
        @filters = filter_params
        templates = BlocksQuery.new(organization: current_organization, user: panel_actor)
                               .call(@filters.merge(origin: "global")).to_a
        @groups = BlockTemplateGroups.new(templates).by_sport
        @count = templates.size
        @items_counts = items_counts(templates)
        @nutrition = Blocks::NutritionQuery.call(templates)
        @library_empty = templates.empty? && !Block.global.published.exists?
        # Searching and filtering only swap the list's Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      def show
        authorize context(template), :show?
        @template = template
        @filters = filter_params
        @preview = BlockPreview.new(template)
        @items_count = items_counts([ template ])[template.id]
        @can_duplicate = LibraryItemPolicy.new(panel_actor, context(template)).duplicate?
      end

      def duplicate
        authorize context(template), :duplicate?
        copy = Blocks::DuplicateBlock.call(template, organization: current_organization, user: panel_author)
        audit_resource(copy)
        redirect_to edit_backoffice_panel_block_path(copy), status: :see_other, notice: duplicated_notice(copy)
      end

      private

      def template
        @template_record ||= Block.global.published.find(params[:id])
      end

      def context(item = nil)
        LibraryItemPolicy::Context.new(organization: current_organization, item: item)
      end

      # As the own blocks' list, but a program counts its weeks, whatever
      # programs it repeats inside.
      def items_counts(blocks)
        programs = blocks.select { |block| block.kind == "training_program" }
        weeks = Blocks::TreeQuery.all(programs).transform_values do |tree|
          Blocks::Schedule.new(tree).length_days / Blocks::Schedule::DAYS_IN_WEEK
        end
        BlocksQuery.items_counts(blocks).merge(weeks)
      end

      def duplicated_notice(copy)
        key = copy.composite? ? "duplicated_composite" : "duplicated"
        t("backoffice.panel.library.templates.flash.#{key}", name: copy.name, organization: current_organization.name)
      end

      def filter_params
        params.permit(*FILTERS).to_h.symbolize_keys.compact_blank
      end
    end
  end
end
