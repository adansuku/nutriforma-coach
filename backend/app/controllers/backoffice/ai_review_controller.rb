# frozen_string_literal: true

module Backoffice
  # Staff AI page (NUTRI-055): generate global content with AI and review
  # the queue of global AI drafts before they reach the catalog.
  #   GET    /admin/ai_review                       form, last global generations, queue
  #   POST   /admin/ai_review/generations           Ai::StartGeneration (global, no quota)
  #   GET    /admin/ai_review/generations/:id       one generation's card (polled as a Turbo Frame)
  #   PATCH  /admin/ai_review/:kind/:id/publish     publish a queued draft
  #   DELETE /admin/ai_review/:kind/:id             discard it (Library::DestroyItem; in use → alert)
  # Only global AI drafts are reachable here (anything else 404); staff
  # auth in BaseController.
  class AiReviewController < BaseController
    GENERATIONS_SIZE = 10
    KIND_MODELS = { "recipes" => Recipe, "exercises" => Exercise }.freeze

    def index
      @brief = Ai::Brief.new(kind: AiGeneration::ITEM_KINDS.include?(params[:kind]) ? params[:kind] : "exercise")
      load_page
    end

    def generate
      result = Ai::StartGeneration.call(organization: nil, brief_params: brief_params, admin: current_admin)
      if result.success?
        generation = result.generation
        redirect_to backoffice_ai_review_path(kind: generation.kind), status: :see_other,
                                                                      notice: t("backoffice.ai_review.flash.started.#{generation.kind}",
                                                                                count: generation.count)
      else
        @brief = result.brief
        load_page
        render :index, status: :unprocessable_content
      end
    end

    def generation
      @generation = AiGeneration.global.find(params[:id])
      @items = AiGenerationItemsQuery.new([ @generation ]).call
      render layout: "turbo_rails/frame" if turbo_frame_request?
    end

    def publish
      item = queued_item
      if item.update(status: "published")
        redirect_to backoffice_ai_review_path, status: :see_other,
                                               notice: t("backoffice.ai_review.flash.published", name: item.name)
      else
        redirect_to backoffice_ai_review_path, status: :see_other,
                                               alert: t("backoffice.ai_review.flash.publish_failed",
                                                        name: item.name_in_database,
                                                        errors: item.errors.full_messages.to_sentence)
      end
    end

    def destroy
      item = queued_item
      if ::Library::DestroyItem.call(item)
        redirect_to backoffice_ai_review_path, status: :see_other,
                                               notice: t("backoffice.ai_review.flash.discarded", name: item.name)
      else
        redirect_to backoffice_ai_review_path, status: :see_other,
                                               alert: t("backoffice.ai_review.flash.in_use", name: item.name)
      end
    end

    private

    def load_page
      @quota = Ai::Quota.new(nil)
      @generations = AiGeneration.global.recent.includes(:admin).limit(GENERATIONS_SIZE).to_a
      @items = AiGenerationItemsQuery.new(@generations).call
      @recipes = Recipe.global.ai_generated.draft.order(created_at: :desc)
      @exercises = Exercise.global.ai_generated.draft.order(created_at: :desc)
    end

    def brief_params
      params.require(:brief).permit(*Ai::Brief::PERMITTED)
    end

    # A global AI draft still waiting for review; anything else is 404.
    def queued_item
      KIND_MODELS.fetch(params[:kind]).global.ai_generated.draft.find(params[:id])
    end
  end
end
