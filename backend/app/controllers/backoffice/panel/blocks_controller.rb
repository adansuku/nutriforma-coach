# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's blocks: training sessions, weeks and programs
    # (NUTRI-051) and nutrition meals, days and weeks (NUTRI-052), over the
    # same domain code as the API (V1::BlocksController):
    #   GET    /admin/panel/blocks?kind=&q=&sport=      list per kind (search, sport of the training kinds → Turbo Frame)
    #   GET    /admin/panel/blocks/new?kind=            editor of a new block
    #   POST   /admin/panel/blocks                      Blocks::SaveBlock.create
    #   GET    /admin/panel/blocks/:id/edit             editor
    #   PATCH  /admin/panel/blocks/:id                  Blocks::SaveBlock.update (409 on a stale version)
    #   DELETE /admin/panel/blocks/:id                  Library::DestroyItem (in use → alert)
    #   POST   /admin/panel/blocks/:id/duplicate        Blocks::DuplicateBlock → the copy's editor
    #   POST   /admin/panel/blocks/nutrition_preview    live totals of the editor's form (Turbo Stream)
    #   POST   /admin/panel/blocks/:id/scale            Blocks::ScaleBlock (copy → its editor; in place → 409 on a stale version)
    # One form per block: its rows replace the stored ones. Scope first (a
    # block of another organization is 404), then authorize with
    # LibraryItemPolicy (→ 403 page).
    #
    # Nutrition totals are always computed by the backend: the editor page
    # and the preview render the same partials from Blocks::DraftNutrition
    # (the saved block, or the submitted rows), so they match the API.
    class BlocksController < BaseController
      include BlockEditorForm

      skip_after_action :audit_support_write, only: :nutrition_preview

      def index
        authorize context, :index?
        @kind = selected_kind(params[:kind])
        @search = params[:q].to_s.strip
        # A nutrition block has no sport: the filter is only for training.
        @sport = Block::TRAINING_KINDS.include?(@kind) ? params[:sport].to_s.presence : nil
        @blocks = BlocksQuery.new(organization: current_organization, user: panel_actor)
                             .call(kind: @kind, q: @search, sport: @sport).to_a
        @counts = BlocksQuery.items_counts(@blocks)
        load_block_lengths(@blocks) if @kind == "training_program"
        @nutrition = Blocks::NutritionQuery.call(@blocks)
        @has_blocks = @blocks.any? || Block.where(organization_id: current_organization.id, kind: @kind).exists?
        @can_create = library_policy(context).create?
        # Searching and filtering only swap the list's Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      def new
        authorize context, :create?
        @block = Block.new(organization: current_organization, kind: selected_kind(params[:kind]), status: "draft")
        render_editor(rows: [])
      end

      def create
        authorize context(nil, status: block_attributes[:status]), :create?
        kind = block_attributes[:kind].to_s
        unknown_kind! unless Block::KINDS.include?(kind)
        record = Blocks::SaveBlock.create(organization: current_organization, user: panel_author,
                                          attributes: block_attributes, **block_items(kind))
        audit_resource(record)
        redirect_to edit_backoffice_panel_block_path(record), status: :see_other,
                                                             notice: t("backoffice.panel.blocks.flash.created", name: record.name)
      rescue ActiveRecord::RecordInvalid => e
        @block = Block.new(organization: current_organization, kind: selected_kind(kind), status: "draft")
        @block.assign_attributes(block_attributes.except(:kind).slice(*Blocks::SaveBlock::ATTRIBUTES))
        render_editor(rows: draft_rows(@block.kind), errors: error_messages(e.record), status: :unprocessable_content,
                      nutrition: draft_nutrition(@block))
      end

      def edit
        authorize context(block), :update?
        @block = block
        render_editor(rows: stored_rows(block))
      end

      # Live totals of a nutrition editor: the same form it saves (never
      # written), answered with the Turbo Stream that replaces its figures.
      def nutrition_preview
        authorize context, :index?
        kind = block_body[:kind].to_s
        return head :unprocessable_content unless Block::NUTRITION_KINDS.include?(kind)

        @kind = kind
        @nutrition = Blocks::DraftNutrition.new(organization: current_organization, kind: kind,
                                                recipes: preview_recipe_rows, slots: slot_rows.grep(Hash),
                                                target: preview_target)
        @row_keys = preview_recipe_rows.each_with_index.map { |row, index| row["key"].presence || index }
        render formats: :turbo_stream
      end

      # Copy (default; a draft, so `create?` as a draft) or in place
      # (`update?`, with the version the editor was loaded at).
      def scale
        in_place = ActiveModel::Type::Boolean.new.cast(params[:in_place]) == true
        block # scope first: another organization's block is 404 before any 403
        authorize(in_place ? context(block) : context(nil, status: "draft"), in_place ? :update? : :create?)
        result = Blocks::ScaleBlock.call(block, organization: current_organization, user: panel_author,
                                                target_kcal: params[:target_kcal], in_place: in_place,
                                                expected_version: params[:version])
        audit_resource(result, action: in_place ? :update : :create)
        redirect_to edit_backoffice_panel_block_path(result), status: :see_other,
                                                             notice: scale_notice(result, in_place)
      rescue Blocks::StaleVersion => e
        @block = Block.find(block.id)
        @stale_version = e.current_version
        render_editor(rows: stored_rows(@block), version: params[:version], status: :conflict)
      rescue ActiveRecord::RecordInvalid => e
        @block = Block.find(block.id)
        flash.now[:alert] = t("backoffice.panel.blocks.flash.scale_failed", message: e.record.errors.full_messages.to_sentence)
        render_editor(rows: stored_rows(@block), status: :unprocessable_content)
      end

      # `kind` is immutable: sending a different one is a 422 (as the API).
      def update
        authorize context(block, status: block_attributes[:status]), :update?
        audit_resource(block)
        Blocks::SaveBlock.update(block, attributes: block_attributes, expected_version: block_body[:version],
                                        **block_items(block.kind))
        redirect_to edit_backoffice_panel_block_path(block), status: :see_other,
                                                            notice: t("backoffice.panel.blocks.flash.updated")
      rescue Blocks::StaleVersion => e
        rerender_update(stale_version: e.current_version, status: :conflict)
      rescue ActiveRecord::RecordInvalid => e
        rerender_update(errors: error_messages(e.record), status: :unprocessable_content)
      end

      def destroy
        authorize context(block), :destroy?
        audit_resource(block)
        if ::Library::DestroyItem.call(block)
          redirect_to backoffice_panel_blocks_path(kind: block.kind), status: :see_other,
                                                                      notice: t("backoffice.panel.blocks.flash.destroyed", name: block.name)
        else
          skip_support_audit! # In use: nothing was deleted.
          redirect_to backoffice_panel_blocks_path(kind: block.kind), status: :see_other,
                                                                      alert: t("backoffice.panel.blocks.flash.in_use", name: block.name)
        end
      end

      def duplicate
        authorize context(block), :duplicate?
        copy = Blocks::DuplicateBlock.call(block, organization: current_organization, user: panel_author)
        audit_resource(copy)
        redirect_to edit_backoffice_panel_block_path(copy), status: :see_other,
                                                           notice: t("backoffice.panel.blocks.flash.duplicated")
      end

      private

      # Blocks of the active organization only: another one's is 404.
      def block
        @block_record ||= Block.where(organization_id: current_organization.id).find(params[:id])
      end

      def selected_kind(value)
        Block::KINDS.include?(value.to_s) ? value.to_s : Block::KINDS.first
      end

      def scale_notice(result, in_place)
        key = in_place ? "scaled_in_place" : "scaled_copy"
        t("backoffice.panel.blocks.flash.#{key}", name: result.name, kcal: result.target&.dig("kcal"))
      end

      # The target the preview computes deviation against: the form's (blank
      # inputs dropped by Nutrition::BlockTarget), none when not sent.
      def preview_target
        block_body.key?(:target) ? submitted_target : nil
      end

      # The nutrition the editor shows: the saved block, or (re-rendering a
      # failed save) the submitted rows and target.
      def draft_nutrition(record)
        return unless record.nutrition?

        Blocks::DraftNutrition.new(organization: current_organization, kind: record.kind,
                                   recipes: preview_recipe_rows, slots: slot_rows.grep(Hash),
                                   target: block_body.key?(:target) ? submitted_target : record.target_in_database)
      end

      def unknown_kind!
        record = Block.new(organization: current_organization)
        record.errors.add(:kind, :inclusion, value: block_attributes[:kind])
        raise ActiveRecord::RecordInvalid, record
      end

      # The stored block again (fresh, unlocked) with the submitted
      # attributes and rows on top, and the version the user edited.
      def rerender_update(status:, errors: [], stale_version: nil)
        stored = Block.find(block.id)
        @can_set_status = can_set_status?(stored)
        @block = stored
        @block.assign_attributes(block_attributes.except(:kind).slice(*Blocks::SaveBlock::ATTRIBUTES))
        @stale_version = stale_version
        render_editor(rows: draft_rows(stored.kind), errors: errors, version: block_body[:version], status: status,
                      nutrition: draft_nutrition(stored))
      end

      def stored_rows(record)
        if record.session?
          record.block_exercises.includes(:exercise).to_a
        elsif record.recipe_leaf?
          Blocks::NutritionQuery.new([ record ]).rows(record.id).map do |row|
            { key: row.id, recipe: row.recipe, servings: row.servings, meal_type: row.meal_type, time: row.time,
              notes: row.notes }
          end
        else
          record.slots.includes(:child_block).to_a
        end
      end

      def draft_rows(kind)
        case kind
        when "training_session" then draft_exercise_rows
        when *Block::RECIPE_KINDS then draft_recipe_rows
        else draft_slots(kind)
        end
      end

      # The record of RecordInvalid may be the block or one of its rows: a
      # row's messages are prefixed with its exercise, recipe or child block.
      def error_messages(record)
        item = record.exercise&.name if record.is_a?(BlockExercise)
        item = record.recipe&.name if record.is_a?(BlockRecipe)
        item = record.child_block&.name if record.is_a?(BlockSlot)
        messages = record.errors.full_messages
        return messages if item.blank?

        messages.map { |message| t("backoffice.panel.blocks.editor.row_error", item: item, message: message) }
      end

      def can_set_status?(record)
        return library_policy(context(nil, status: "published")).create? if record.new_record?

        library_policy(context(record, status: record.published? ? "draft" : "published")).update?
      end

      def render_editor(rows:, errors: [], version: nil, status: :ok, nutrition: nil)
        @rows = rows
        @errors = errors
        @version = version || @block.version
        @can_set_status = can_set_status?(@block) unless defined?(@can_set_status)
        @sports = Sport.active.ordered.to_a
        @children_counts = @block.composite? ? BlocksQuery.items_counts(rows.map(&:child_block)) : {}
        @nutrition = nutrition || editor_nutrition
        render :edit, status: status
      end

      def editor_nutrition
        return unless @block.nutrition?
        return Blocks::DraftNutrition.for_block(@block) if @block.persisted?

        Blocks::DraftNutrition.new(organization: current_organization, kind: @block.kind)
      end
    end
  end
end
