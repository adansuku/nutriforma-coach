# frozen_string_literal: true

module Backoffice
  # AI images of recipes and exercises (NUTRI-058), shared by the coach panel
  # (an organization's items, Panel::ItemImagesController) and staff (the
  # global catalog, ItemImagesController). Every action is a thin call to the
  # Images services (StartItem, Approve, Discard), which decide who may do
  # what (Images::Access): a `forbidden` answer is the 403 page.
  #   GET  …/images                      drafts waiting for review, by batch
  #   GET  …/images/progress             generations in flight (polling card)
  #   POST …/images/approve_all          approve every draft (or one batch)
  #   GET  …/images/:id                  one generation's card (polling)
  #   POST …/images/:id/approve|discard  review a draft
  #   POST …/:kind/:item_id/images       generate for one item (optional note)
  # Scope first (another organization's item or generation → 404). The
  # including controller defines: image_actor, image_area, image_organization,
  # find_image_item, image_generations, authorize_images(item = nil) and,
  # optionally, audit_image / skip_image_audit.
  module ItemImagePages
    extend ActiveSupport::Concern

    KIND_MODELS = { "exercises" => Exercise, "recipes" => Recipe }.freeze
    DRAFTS_SIZE = 100
    REVIEWED_KEYS = { approve: "approved", discard: "discarded" }.freeze
    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/
    PANEL_ANCHOR = "item-image-panel"

    def index
      authorize_images
      scope = pending_drafts
      @total = scope.count
      @drafts = scope.recent.includes(:sample).with_attached_image.limit(DRAFTS_SIZE).to_a
      @in_flight = in_flight.count
    end

    def progress
      authorize_images
      @in_flight = in_flight.count
      @ready = pending_drafts.count
      render layout: "turbo_rails/frame" if turbo_frame_request?
    end

    def show
      @generation = find_generation
      authorize_generation(@generation)
      render layout: "turbo_rails/frame" if turbo_frame_request?
    end

    def create
      item = find_image_item
      authorize_images(item)
      result = Images::StartItem.call(item: item, actor: image_actor, note: params.dig(:image, :note))
      return forbidden if result.error == :forbidden

      if result.success?
        audit_image(result.generation)
        flash[:notice] = t("backoffice.item_images.flash.started", name: item.name)
      else
        skip_image_audit
        flash[:alert] = result.error_message
      end
      redirect_to return_path(item), status: :see_other
    end

    def approve
      review(:approve) { |generation| Images::Approve.call(generation: generation, actor: image_actor) }
    end

    def discard
      review(:discard) { |generation| Images::Discard.call(generation: generation, actor: image_actor) }
    end

    def approve_all
      authorize_images
      tally = Hash.new(0)
      approve_in_order(tally)
      return forbidden if tally[:approved].zero? && tally[:forbidden].positive?

      skip_image_audit if tally[:approved].zero?
      flash_bulk(tally)
      redirect_to helpers.item_images_path_for(image_area), status: :see_other
    end

    private

    def pending_drafts
      image_generations.pending_review.where(status: "succeeded")
    end

    def in_flight
      image_generations.unfinished
    end

    def find_generation
      image_generations.find(params[:id])
    end

    def authorize_generation(generation)
      authorize_images(generation.sample)
    end

    def review(action)
      generation = find_generation
      authorize_generation(generation)
      result = yield(generation)
      return forbidden if result.error == :forbidden

      if result.success?
        audit_image(generation.sample)
        flash[:notice] = t("backoffice.item_images.flash.#{REVIEWED_KEYS.fetch(action)}", name: generation.sample.name)
      else
        skip_image_audit
        flash[:alert] = result.error_message
      end
      redirect_to return_path(generation.sample), status: :see_other
    end

    # Newest first, so approving a draft discards the older ones of its item
    # (Images::Approve) and those are skipped, not counted as failures.
    def approve_in_order(tally)
      scope = pending_drafts
      scope = scope.where(batch_id: batch_filter) if params.key?(:batch_id)
      scope.recent.includes(:sample).each do |generation|
        next unless generation.reload.review_status == "pending"

        result = Images::Approve.call(generation: generation, actor: image_actor)
        if result.success?
          audit_image(generation.sample) if tally[:approved].zero?
          tally[:approved] += 1
        else
          tally[result.error == :forbidden ? :forbidden : :failed] += 1
        end
      end
    end

    # A batch id, or "none" for the drafts that came one by one.
    def batch_filter
      return nil if params[:batch_id] == "none"

      raise ActiveRecord::RecordNotFound unless UUID.match?(params[:batch_id].to_s)

      params[:batch_id]
    end

    def flash_bulk(tally)
      flash[:notice] = t("backoffice.item_images.flash.approved_all", count: tally[:approved]) if tally[:approved].positive?
      skipped = tally[:failed] + tally[:forbidden]
      flash[:alert] = t("backoffice.item_images.flash.approve_skipped", count: skipped) if skipped.positive?
      flash[:alert] ||= t("backoffice.item_images.flash.nothing_to_approve") if tally[:approved].zero?
    end

    def return_path(item)
      if params[:return_to] == "drafts" || item.nil?
        helpers.item_images_path_for(image_area)
      else
        helpers.item_edit_path_for(item, image_area, anchor: PANEL_ANCHOR)
      end
    end

    def kind_model
      KIND_MODELS.fetch(params[:kind]) { raise ActiveRecord::RecordNotFound }
    end

    def audit_image(_record); end

    def skip_image_audit; end
  end
end
