# frozen_string_literal: true

module Backoffice
  module Panel
    # «IA» of the coach panel (NUTRI-055): ask the AI for draft exercises or
    # recipes for the organization's library, or (NUTRI-056) a draft block —
    # training session/week/program, nutrition day/week — built from it,
    # over Ai::StartGeneration.
    #   GET  /admin/panel/ai          form (?kind=<any AiGeneration::KINDS>
    #                                 preselects it), monthly usage and the
    #                                 last generations
    #   POST /admin/panel/ai          queue a generation (invalid brief or
    #                                 quota reached → 422 with the form)
    #   GET  /admin/panel/ai/:id      one generation's card; while it runs the
    #                                 card polls it as a Turbo Frame
    # Scope first (another organization's generation → 404), then authorize
    # with AiGenerationPolicy (no `generate_ai` → 403 page). The drafts are
    # reviewed and published in the library, under LibraryItemPolicy; a
    # block in the block editor. A block brief may name one of the clients in
    # the actor's reach (CoachClientPolicy::Scope, as the clients list): the
    # form offers them and Ai::StartGeneration checks it again.
    class AiGenerationsController < BaseController
      LIST_SIZE = 20
      DEFAULT_KIND = "exercise"

      def index
        authorize current_organization, :index?, policy_class: AiGenerationPolicy
        @brief = Ai::Brief.new(kind: preselected_kind)
        load_page
      end

      def create
        authorize current_organization, :create?, policy_class: AiGenerationPolicy
        result = Ai::StartGeneration.call(organization: current_organization, brief_params: brief_params,
                                          user: panel_actor)
        return render_invalid(result.brief) unless result.success?

        audit_resource(result.generation)
        # Back to the form with the same kind, ready for the next brief.
        redirect_to backoffice_panel_ai_generations_path(kind: result.generation.kind), status: :see_other,
                                                                                         notice: started_notice(result.generation)
      end

      def show
        @generation = generations.find(params[:id])
        authorize @generation, :show?
        @items = AiGenerationItemsQuery.new([ @generation ]).call
        load_block_details([ @generation ])
        # The polling card swaps only its Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      private

      # This organization's generations the actor may see; anything else 404.
      def generations
        policy_scope(AiGeneration, policy_scope_class: AiGenerationPolicy::Scope)
          .where(organization_id: current_organization.id)
      end

      def load_page
        @quota = Ai::Quota.new(current_organization)
        @generations = generations.recent.includes(:user, :block).limit(LIST_SIZE).to_a
        @items = AiGenerationItemsQuery.new(@generations).call
        @client_options = client_links(current_organization.coach_clients.active)
                          .map { |link| [ helpers.panel_client_name(link), link.id ] }.sort_by { |name, _id| name.downcase }
        load_block_details(@generations)
      end

      # What the block cards show with bounded queries: the root blocks'
      # direct item counts and the names of the clients their briefs named
      # (only those still in the actor's reach).
      def load_block_details(list)
        @block_counts = BlocksQuery.items_counts(list.filter_map(&:block))
        client_ids = list.filter_map { |generation| generation.brief.to_h["client_id"].presence if generation.block? }.uniq
        links = client_ids.empty? ? [] : client_links(current_organization.coach_clients.where(id: client_ids))
        @client_names = links.to_h { |link| [ link.id, helpers.panel_client_name(link) ] }
      end

      def client_links(relation)
        policy_scope(relation, policy_scope_class: CoachClientPolicy::Scope).includes(:client).to_a
      end

      def render_invalid(brief)
        @brief = brief
        load_page
        render :index, status: :unprocessable_content
      end

      def brief_params
        params.require(:brief).permit(*Ai::Brief::PERMITTED)
      end

      def started_notice(generation)
        t("backoffice.panel.ai.flash.started.#{generation.kind}", count: generation.count)
      end

      def preselected_kind
        AiGeneration::KINDS.include?(params[:kind]) ? params[:kind] : DEFAULT_KIND
      end
    end
  end
end
