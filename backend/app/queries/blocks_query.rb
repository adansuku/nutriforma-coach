# frozen_string_literal: true

# Lists the blocks an organization can use (NUTRI-046/047), ordered by name,
# id: its own unless `origin` says otherwise. Filters (all optional; an
# unknown value matches nothing):
#   origin      - organization (default: its own blocks) | global (the
#                 published templates of Nutriforma, NUTRI-114) | all (both)
#   q           - accent-insensitive substring of the name (unaccent ILIKE)
#   kind        - one kind or a comma list ("training_week,training_program")
#   sport       - that sport or one whose content it shares
#                 (Sport.content_keys: gym also lists strength)
#   session_type, status, source - exact value
#   tags        - comma list or array: blocks having all of them
#   exercise_id - session blocks that prescribe that exercise
#   recipe_id   - meal / nutrition day blocks that use that recipe
#   mine        - "true": only blocks created by the user (none for an
#                 actor without an account, the staff's SupportActor)
class BlocksQuery
  include Library::SearchFilters

  EXACT_FILTERS = %i[session_type status source].freeze
  FILTERS = [ :origin, :q, :kind, :tags, :exercise_id, :recipe_id, :mine, :sport, *EXACT_FILTERS ].freeze

  def initialize(organization:, user:)
    @organization = organization
    @user = user
  end

  def call(filters = {})
    filters = filters.to_h.symbolize_keys
    scope = by_origin(filters[:origin].presence.to_s)
    scope = by_name(scope, filters[:q]) if filters[:q].present?
    scope = scope.where(kind: list(filters[:kind])) if filters[:kind].present?
    scope = scope.where(sport: Sport.content_keys(filters[:sport].to_s)) if filters[:sport].present?
    scope = exact(scope, filters)
    scope = contains_all(scope, :tags, filters[:tags]) if filters[:tags].present?
    scope = with_exercise(scope, filters[:exercise_id]) if filters[:exercise_id].present?
    scope = with_recipe(scope, filters[:recipe_id]) if filters[:recipe_id].present?
    scope = mine(scope) if ActiveModel::Type::Boolean.new.cast(filters[:mine])
    scope.order(:name, :id)
  end

  # Exercises of each session block, recipes of each meal / nutrition day
  # and slots of each composite, one grouped query per kind of row present:
  # { block_id => count } (0 when missing).
  def self.items_counts(blocks)
    blocks = Array(blocks)
    { BlockExercise => [ :block_id, :session? ], BlockRecipe => [ :block_id, :recipe_leaf? ],
      BlockSlot => [ :parent_block_id, :composite? ] }.each_with_object(Hash.new(0)) do |(model, (column, kind)), counts|
      ids = blocks.select(&kind).map(&:id)
      counts.merge!(model.where(column => ids).group(column).count) if ids.any?
    end
  end

  private

  def model
    Block
  end

  def by_origin(origin)
    case origin
    when "", "organization" then Block.where(organization_id: @organization.id)
    when "global" then Block.global.published
    when "all" then Block.library_for(@organization)
    else Block.none
    end
  end

  def mine(scope)
    @user&.id.nil? ? scope.none : scope.where(created_by_id: @user.id)
  end

  def exact(scope, filters)
    EXACT_FILTERS.reduce(scope) do |relation, key|
      filters[key].present? ? relation.where(key => filters[key].to_s) : relation
    end
  end

  def with_exercise(scope, exercise_id)
    scope.where(id: BlockExercise.where(exercise_id: exercise_id.to_s).select(:block_id))
  end

  def with_recipe(scope, recipe_id)
    scope.where(id: BlockRecipe.where(recipe_id: recipe_id.to_s).select(:block_id))
  end
end
