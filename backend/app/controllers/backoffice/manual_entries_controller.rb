# frozen_string_literal: true

module Backoffice
  # Internal team manual (NUTRI-040): staff read and write it in the panel.
  class ManualEntriesController < BaseController
    before_action :set_entry, only: %i[show edit update destroy]

    def index
      authorize ManualEntry
      @entries_by_category = policy_scope(ManualEntry).in_reading_order.group_by(&:category)
    end

    def show; end

    def new
      @entry = authorize(ManualEntry.new)
    end

    def edit; end

    def create
      @entry = authorize(ManualEntry.new(entry_params))
      if @entry.save
        redirect_to backoffice_manual_entry_path(@entry), notice: t("backoffice.manual.created")
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @entry.update(entry_params)
        redirect_to backoffice_manual_entry_path(@entry), notice: t("backoffice.manual.updated")
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @entry.destroy!
      redirect_to backoffice_manual_entries_path, notice: t("backoffice.manual.destroyed")
    end

    private

    def set_entry
      @entry = authorize(policy_scope(ManualEntry).find(params[:id]))
    end

    # `key` belongs to the seeds and is never taken from the form.
    def entry_params
      params.require(:manual_entry).permit(:title, :category, :position, :body)
    end
  end
end
