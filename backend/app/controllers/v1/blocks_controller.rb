# frozen_string_literal: true

module V1
  # An organization's reusable blocks: training sessions, weeks and programs
  # (NUTRI-046); meals, nutrition days and weeks (NUTRI-047). Permissions are
  # the library cells (LibraryItemPolicy); rules live in Blocks::* services.
  # The published global templates (NUTRI-114) are read-only here: listed with
  # `origin`, shown, duplicated and scaled into a copy.
  # Contract in docs/03-api → §12.
  #   GET    /v1/organizations/:organization_id/blocks
  #   GET    /v1/organizations/:organization_id/blocks/:id
  #   POST   /v1/organizations/:organization_id/blocks
  #   PATCH  /v1/organizations/:organization_id/blocks/:id      (409 on a stale `version`)
  #   DELETE /v1/organizations/:organization_id/blocks/:id      (422 when used by another block)
  #   POST   /v1/organizations/:organization_id/blocks/:id/duplicate
  #   POST   /v1/organizations/:organization_id/blocks/from_session
  #   POST   /v1/organizations/:organization_id/blocks/from_plan_day
  #   POST   /v1/organizations/:organization_id/blocks/:id/scale    (copy → 201, in_place → 200)
  # The schedule preview is V1::BlockSchedulesController.
  class BlocksController < BaseController
    include OrganizationBlocks

    PERMITTED = [ :kind, :name, :description, :sport, :session_type, :status, :allow_substitutions, { tags: [] } ].freeze
    EXERCISE_FIELDS = [ :exercise_id, :sets, :reps, :duration_seconds, :distance_m, :intensity, :rest_seconds,
                        :rounds, :notes, { metrics: {} } ].freeze
    RECIPE_FIELDS = %i[recipe_id servings meal_type time notes].freeze
    SLOT_FIELDS = %i[child_block_id day_offset].freeze
    # Accept flat bodies as well as `{ "block": { ... } }`.
    wrap_parameters :block, include: %i[kind name description sport session_type tags status target exercises recipes
                                        slots version session_id nutrition_plan_id day target_kcal in_place
                                        allow_substitutions]

    rescue_from Blocks::StaleVersion, with: :stale_version

    def index
      authorize context
      blocks = BlocksQuery.new(organization: organization, user: current_user).call(filter_params).to_a
      counts = BlocksQuery.items_counts(blocks)
      nutrition = Blocks::NutritionQuery.call(blocks)
      render json: blocks.map { |item|
        BlockSerializer.summary(item, items_count: counts[item.id], nutrition: nutrition[item.id])
      }, status: :ok
    end

    def show
      authorize context(block)
      render_block(block)
    end

    def create
      authorize context(nil, status: block_params[:status])
      render_block(Blocks::SaveBlock.create(organization: organization, user: current_user,
                                            attributes: block_attributes, **items),
                   status: :created)
    end

    def update
      authorize context(block, status: block_params[:status])
      render_block(Blocks::SaveBlock.update(block, attributes: block_attributes, expected_version: body[:version],
                                                   **items))
    end

    def destroy
      authorize context(block)
      return head :no_content if ::Library::DestroyItem.call(block)

      render json: { error: I18n.t("errors.blocks.in_use") }, status: :unprocessable_content
    end

    def duplicate
      authorize context(block)
      render_block(Blocks::DuplicateBlock.call(block, organization: organization, user: current_user), status: :created)
    end

    # The session must belong to a client in the user's reach (else 404).
    def from_session
      session = Blocks::SessionsInReachQuery.call(user: current_user, organization: organization).find(body[:session_id])
      authorize context(nil, status: block_params[:status]), :create?
      render_block(Blocks::SaveFromSession.call(organization: organization, user: current_user, session: session,
                                                attributes: block_params.except(:kind, :session_type)),
                   status: :created)
    end

    # The plan must belong to a client in the user's reach (else 404).
    def from_plan_day
      plan = Blocks::NutritionPlansInReachQuery.call(user: current_user, organization: organization)
                                               .find(body[:nutrition_plan_id])
      authorize context(nil, status: block_params[:status]), :create?
      render_block(Blocks::SaveFromPlanDay.call(organization: organization, user: current_user, plan: plan,
                                                day: body[:day], attributes: block_params.except(:kind, :session_type)),
                   status: :created)
    end

    # A scaled copy is a new draft (create); scaling in place edits the block.
    def scale
      source = block
      in_place = ActiveModel::Type::Boolean.new.cast(body[:in_place]) || false
      in_place ? authorize(context(source), :update?) : authorize(context(nil, status: "draft"), :create?)
      render_block(Blocks::ScaleBlock.call(source, organization: organization, user: current_user,
                                                   target_kcal: body[:target_kcal], in_place: in_place,
                                                   expected_version: body[:version]),
                   status: in_place ? :ok : :created)
    end

    private

    def items
      { exercises: rows(:exercises, EXERCISE_FIELDS), recipes: rows(:recipes, RECIPE_FIELDS),
        slots: rows(:slots, SLOT_FIELDS) }
    end

    # Reloaded with its rows so the body reflects what was stored.
    def render_block(record, status: :ok)
      loaded = Block.includes(block_exercises: :exercise, slots: :child_block).find(record.id)
      blocks = [ loaded, *loaded.slots.map(&:child_block) ]
      nutrition = Blocks::NutritionQuery.new(blocks)
      render json: BlockSerializer.detail(loaded, counts: BlocksQuery.items_counts(blocks), length_days: length_days(loaded),
                                                  nutrition: nutrition.summaries,
                                                  recipes: [ nutrition.rows(loaded.id), nutrition.totals(loaded.id) ]),
             status: status
    end

    def length_days(record)
      Blocks::Schedule.new(Blocks::TreeQuery.call(record)).length_days
    rescue Blocks::Schedule::TooDeep
      nil
    end

    def block_params
      @block_params ||= body.permit(*PERMITTED)
    end

    # `target` (NUTRI-052) goes as sent, whatever its shape: permitting it
    # would silently drop unknown keys, nested values or a null (which
    # clears it), and the model validates it whole (422).
    def block_attributes
      attributes = block_params.to_h
      return attributes unless body.key?(:target)

      target = body[:target]
      attributes.merge(target: target.is_a?(ActionController::Parameters) ? target.to_unsafe_h : target)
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
