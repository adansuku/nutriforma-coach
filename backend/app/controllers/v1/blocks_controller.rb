# frozen_string_literal: true

module V1
  # An organization's reusable blocks (NUTRI-046): training sessions, weeks
  # and programs. Permissions are the library cells (LibraryItemPolicy);
  # rules live in Blocks::* services. Contract in docs/03-api → §12.
  #   GET    /v1/organizations/:organization_id/blocks
  #   GET    /v1/organizations/:organization_id/blocks/:id
  #   POST   /v1/organizations/:organization_id/blocks
  #   PATCH  /v1/organizations/:organization_id/blocks/:id      (409 on a stale `version`)
  #   DELETE /v1/organizations/:organization_id/blocks/:id      (422 when used by another block)
  #   POST   /v1/organizations/:organization_id/blocks/:id/duplicate
  #   POST   /v1/organizations/:organization_id/blocks/from_session
  # The schedule preview is V1::BlockSchedulesController.
  class BlocksController < BaseController
    include OrganizationBlocks

    PERMITTED = [ :kind, :name, :description, :sport, :session_type, :status, { tags: [] } ].freeze
    EXERCISE_FIELDS = [ :exercise_id, :sets, :reps, :duration_seconds, :distance_m, :intensity, :rest_seconds,
                        :rounds, :notes, { metrics: {} } ].freeze
    SLOT_FIELDS = %i[child_block_id day_offset].freeze
    # Accept flat bodies as well as `{ "block": { ... } }`.
    wrap_parameters :block, include: %i[kind name description sport session_type tags status exercises slots
                                        version session_id]

    rescue_from Blocks::StaleVersion, with: :stale_version

    def index
      authorize context
      blocks = BlocksQuery.new(organization: organization, user: current_user).call(filter_params).to_a
      counts = BlocksQuery.items_counts(blocks)
      render json: blocks.map { |item| BlockSerializer.summary(item, items_count: counts[item.id]) }, status: :ok
    end

    def show
      authorize context(block)
      render_block(block)
    end

    def create
      authorize context(nil, status: block_params[:status])
      render_block(Blocks::SaveBlock.create(organization: organization, user: current_user, attributes: block_params,
                                            exercises: rows(:exercises, EXERCISE_FIELDS), slots: rows(:slots, SLOT_FIELDS)),
                   status: :created)
    end

    def update
      authorize context(block, status: block_params[:status])
      render_block(Blocks::SaveBlock.update(block, attributes: block_params, exercises: rows(:exercises, EXERCISE_FIELDS),
                                                   slots: rows(:slots, SLOT_FIELDS), expected_version: body[:version]))
    end

    def destroy
      authorize context(block)
      return head :no_content if ::Library::DestroyItem.call(block)

      render json: { error: I18n.t("errors.blocks.in_use") }, status: :unprocessable_content
    end

    def duplicate
      authorize context(block)
      render_block(Blocks::DuplicateBlock.call(block, user: current_user), status: :created)
    end

    # The session must belong to a client in the user's reach (else 404).
    def from_session
      session = Blocks::SessionsInReachQuery.call(user: current_user, organization: organization).find(body[:session_id])
      authorize context(nil, status: block_params[:status]), :create?
      render_block(Blocks::SaveFromSession.call(organization: organization, user: current_user, session: session,
                                                attributes: block_params.except(:kind, :session_type)),
                   status: :created)
    end

    private

    # Reloaded with its rows so the body reflects what was stored.
    def render_block(record, status: :ok)
      loaded = Block.includes(block_exercises: :exercise, slots: :child_block).find(record.id)
      counts = BlocksQuery.items_counts([ loaded, *loaded.slots.map(&:child_block) ])
      render json: BlockSerializer.detail(loaded, counts: counts, length_days: length_days(loaded)), status: status
    end

    def length_days(record)
      Blocks::Schedule.new(Blocks::TreeQuery.call(record)).length_days
    rescue Blocks::Schedule::TooDeep
      nil
    end

    def block_params
      @block_params ||= body.permit(*PERMITTED)
    end

    # Anything that isn't an object counts as an empty body.
    def body
      value = params[:block]
      value.is_a?(ActionController::Parameters) ? value : ActionController::Parameters.new
    end

    # nil when the body doesn't send `key` (rows kept); otherwise plain
    # hashes. Anything malformed (null, a scalar, an entry that isn't an
    # object) stays non-Hash, so the service rejects it (422).
    def rows(key, fields)
      return unless body.key?(key)

      value = body[key]
      return [ value ] unless value.is_a?(Array)

      value.map { |row| row.is_a?(ActionController::Parameters) ? permit_row(row, fields) : row }
    end

    # `metrics: {}` would silently drop a `metrics` that isn't an object;
    # keep it as sent so the model rejects it (422) instead of saving `{}`.
    def permit_row(row, fields)
      permitted = row.permit(*fields).to_h
      metrics = row[:metrics]
      permitted[:metrics] = metrics if row.key?(:metrics) && !metrics.is_a?(ActionController::Parameters)
      permitted
    end

    def filter_params
      params.permit(*BlocksQuery::FILTERS, tags: [], kind: []).to_h
    end

    def stale_version(error)
      render json: { error: error.message, current_version: error.current_version }, status: :conflict
    end
  end
end
