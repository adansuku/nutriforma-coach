# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's training blocks (NUTRI-051): sessions, weeks and
    # programs, over the same domain code as the API (V1::BlocksController):
    #   GET    /admin/panel/blocks?kind=&q=             list per kind (search → Turbo Frame)
    #   GET    /admin/panel/blocks/new?kind=            editor of a new block
    #   POST   /admin/panel/blocks                      Blocks::SaveBlock.create
    #   GET    /admin/panel/blocks/:id/edit             editor
    #   PATCH  /admin/panel/blocks/:id                  Blocks::SaveBlock.update (409 on a stale version)
    #   DELETE /admin/panel/blocks/:id                  Library::DestroyItem (in use → alert)
    #   POST   /admin/panel/blocks/:id/duplicate        Blocks::DuplicateBlock → the copy's editor
    # One form per block: its rows replace the stored ones. Scope first (a
    # block of another organization, or a nutrition block, is 404), then
    # authorize with LibraryItemPolicy (→ 403 page).
    class BlocksController < BaseController
      include BlockEditorForm

      def index
        authorize context, :index?
        @kind = selected_kind(params[:kind])
        @search = params[:q].to_s.strip
        @blocks = BlocksQuery.new(organization: current_organization, user: current_coach)
                             .call(kind: @kind, q: @search).to_a
        @counts = BlocksQuery.items_counts(@blocks)
        @has_blocks = @blocks.any? || Block.where(organization_id: current_organization.id, kind: @kind).exists?
        @can_create = library_policy(context).create?
        # Searching only swaps the list's Turbo Frame.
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
        unknown_kind! unless Block::TRAINING_KINDS.include?(kind)
        record = Blocks::SaveBlock.create(organization: current_organization, user: current_coach,
                                          attributes: block_attributes, **block_items(kind))
        redirect_to edit_backoffice_panel_block_path(record), status: :see_other,
                                                             notice: t("backoffice.panel.blocks.flash.created", name: record.name)
      rescue ActiveRecord::RecordInvalid => e
        @block = Block.new(organization: current_organization, kind: training_kind(kind), status: "draft")
        @block.assign_attributes(block_attributes.except(:kind))
        render_editor(rows: draft_rows(@block.kind), errors: error_messages(e.record), status: :unprocessable_content)
      end

      def edit
        authorize context(block), :update?
        @block = block
        render_editor(rows: stored_rows(block))
      end

      # `kind` is immutable: sending a different one is a 422 (as the API).
      def update
        authorize context(block, status: block_attributes[:status]), :update?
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
        if ::Library::DestroyItem.call(block)
          redirect_to backoffice_panel_blocks_path(kind: block.kind), status: :see_other,
                                                                      notice: t("backoffice.panel.blocks.flash.destroyed", name: block.name)
        else
          redirect_to backoffice_panel_blocks_path(kind: block.kind), status: :see_other,
                                                                      alert: t("backoffice.panel.blocks.flash.in_use", name: block.name)
        end
      end

      def duplicate
        authorize context(block), :duplicate?
        copy = Blocks::DuplicateBlock.call(block, user: current_coach)
        redirect_to edit_backoffice_panel_block_path(copy), status: :see_other,
                                                           notice: t("backoffice.panel.blocks.flash.duplicated")
      end

      private

      # Training blocks of the active organization only: anything else
      # (another organization, a nutrition block) is 404.
      def block
        @block_record ||= Block.where(organization_id: current_organization.id, kind: Block::TRAINING_KINDS)
                               .find(params[:id])
      end

      def selected_kind(value)
        training_kind(value.to_s)
      end

      def training_kind(value)
        Block::TRAINING_KINDS.include?(value) ? value : Block::TRAINING_KINDS.first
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
        render_editor(rows: draft_rows(stored.kind), errors: errors, version: block_body[:version], status: status)
      end

      def stored_rows(record)
        if record.session?
          record.block_exercises.includes(:exercise).to_a
        else
          record.slots.includes(:child_block).to_a
        end
      end

      def draft_rows(kind)
        kind == "training_session" ? draft_exercise_rows : draft_slots
      end

      # The record of RecordInvalid may be the block or one of its rows: a
      # row's messages are prefixed with its exercise or child block.
      def error_messages(record)
        item = record.exercise&.name if record.is_a?(BlockExercise)
        item = record.child_block&.name if record.is_a?(BlockSlot)
        messages = record.errors.full_messages
        return messages if item.blank?

        messages.map { |message| t("backoffice.panel.blocks.editor.row_error", item: item, message: message) }
      end

      def can_set_status?(record)
        return library_policy(context(nil, status: "published")).create? if record.new_record?

        library_policy(context(record, status: record.published? ? "draft" : "published")).update?
      end

      def render_editor(rows:, errors: [], version: nil, status: :ok)
        @rows = rows
        @errors = errors
        @version = version || @block.version
        @can_set_status = can_set_status?(@block) unless defined?(@can_set_status)
        @sports = Sport.active.ordered.to_a
        @children_counts = @block.session? ? {} : BlocksQuery.items_counts(rows.map(&:child_block))
        render :edit, status: status
      end
    end
  end
end
