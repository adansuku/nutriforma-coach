# frozen_string_literal: true

module Backoffice
  # The batch action «Generar imágenes de los que no tienen foto» of the
  # library lists (NUTRI-058), shared by the coach panel and staff:
  #   GET  …/:kind/images/batch/new  confirmation: how many items, the cost
  #                                  and the budget left (Images::StartBatch.estimate)
  #   POST …/:kind/images/batch      queue them as drafts (Images::StartBatch)
  # The current filters of the list travel in the query string of both. The
  # services decide who may (`forbidden` is the 403 page) and cap a batch.
  # The including controller defines: batch_actor, batch_area,
  # batch_organization, batch_scope(model) and batch_filters.
  module ItemImageBatchPages
    extend ActiveSupport::Concern

    KINDS = { "exercises" => "exercise", "recipes" => "recipe" }.freeze

    def new
      authorize_batch
      @kind = kind
      @filters = batch_filters
      @estimate = Images::StartBatch.estimate(**batch_args)
      forbidden if @estimate.error == :forbidden
    end

    def create
      authorize_batch
      result = Images::StartBatch.call(**batch_args)
      return forbidden if result.error == :forbidden

      unless result.success?
        skip_batch_audit
        return redirect_to(helpers.new_item_image_batch_path_for(kind, batch_area, **batch_filters),
                           status: :see_other, alert: result.error_message)
      end

      audit_batch(result.generations.first)
      flash_result(result)
      redirect_to helpers.item_images_path_for(batch_area), status: :see_other
    end

    private

    def kind
      KINDS.fetch(params[:kind]) { raise ActiveRecord::RecordNotFound }
    end

    def batch_args
      { organization: batch_organization, kind: kind, actor: batch_actor,
        scope: batch_scope(kind == "recipe" ? Recipe : Exercise) }
    end

    def flash_result(result)
      if result.queued.positive?
        flash[:notice] = t("backoffice.item_images.flash.batch_started", count: result.queued)
      else
        skip_batch_audit
      end
      notes = %i[skipped_quota skipped_busy capped].filter_map do |key|
        t("backoffice.item_images.flash.batch_#{key}", count: result.public_send(key)) if result.public_send(key).positive?
      end
      flash[:alert] = notes.join(" ") if notes.any?
    end

    def authorize_batch; end

    def audit_batch(_record); end

    def skip_batch_audit; end
  end
end
