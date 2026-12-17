# frozen_string_literal: true

module V1
  # Shared flow of an organization's library (NUTRI-045), per LibraryItemPolicy.
  # Subclasses (exercises, recipes, foods) declare the model, its query, the
  # permitted body attributes and `wrap_parameters :item, include: ...`.
  #   GET    /v1/organizations/:organization_id/library/<kind>             index
  #   GET    /v1/organizations/:organization_id/library/<kind>/:id         show
  #   POST   /v1/organizations/:organization_id/library/<kind>             create
  #   PATCH  /v1/organizations/:organization_id/library/<kind>/:id         update
  #   DELETE /v1/organizations/:organization_id/library/<kind>/:id         destroy
  #   POST   /v1/organizations/:organization_id/library/<kind>/:id/duplicate
  #   PUT|DELETE /v1/organizations/:organization_id/library/<kind>/:id/favorite
  # Scope first (non-member organization, another organization's item or a
  # global draft → 404), then authorize (→ 403).
  class LibraryItemsController < BaseController
    after_action :verify_authorized

    def index
      authorize context
      items = query_class.new(organization: organization, user: current_user).call(filter_params).to_a
      favorite_ids = ::Library::Favorites.ids_for(current_user, items)
      render json: items.map { |i| LibraryItemSerializer.call(i, favorite: favorite_ids.include?(i.id)) }, status: :ok
    end

    def show
      authorize context(item)
      render_item(item)
    end

    def create
      authorize context(nil, status: item_params[:status])
      created = ::Library::SaveItem.create(model, organization: organization, user: current_user,
                                                  attributes: item_params, ingredients: ingredients)
      render_item(created, status: :created)
    end

    def update
      authorize context(item, status: item_params[:status])
      render_item(::Library::SaveItem.update(item, attributes: item_params, ingredients: ingredients))
    end

    def destroy
      authorize context(item)
      return head :no_content if ::Library::DestroyItem.call(item)

      render json: { error: I18n.t("errors.library.in_use") }, status: :unprocessable_content
    end

    def duplicate
      authorize context(item)
      render_item(::Library::DuplicateItem.call(item, organization: organization, user: current_user), status: :created)
    end

    def add_favorite
      authorize context(item), :favorite?
      ::Library::Favorites.add(current_user, item)
      render_item(item)
    end

    def remove_favorite
      authorize context(item), :favorite?
      ::Library::Favorites.remove(current_user, item)
      render_item(item)
    end

    private

    # Only organizations the user belongs to: anything else is 404.
    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    # Out of this organization's library (another organization's item, a
    # global draft) is 404.
    def item
      @item ||= model.library_for(organization).find(params[:id])
    end

    def context(item = nil, status: nil)
      LibraryItemPolicy::Context.new(organization: organization, item: item, status: status)
    end

    # Reloaded through `detail_scope` so the body reflects what was stored.
    def render_item(record, status: :ok)
      favorite = LibraryFavorite.exists?(user: current_user, item: record)
      render json: LibraryItemSerializer.detail(detail_scope.find(record.id), favorite: favorite), status: status
    end

    def detail_scope
      model
    end

    # Flat or wrapped body; anything that isn't an object counts as empty.
    def item_params
      @item_params ||= wrapped_body.permit(*self.class::PERMITTED)
    end

    def wrapped_body
      value = params[:item]
      value.is_a?(ActionController::Parameters) ? value : ActionController::Parameters.new
    end

    # Only recipes take ingredients.
    def ingredients
      nil
    end

    def filter_params
      params.permit(:q, :status, :origin, :favorites, *self.class::FILTERS).to_h
    end

    # A global item is visible but read-only: say so instead of the generic 403.
    def forbidden(error)
      record = error.record
      return super unless record.is_a?(LibraryItemPolicy::Context) && record.item&.global?

      render json: { error: I18n.t("errors.library.global_read_only") }, status: :forbidden
    end
  end
end
