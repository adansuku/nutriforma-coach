# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's recipe library (NUTRI-052): its own recipes plus the
    # published global catalog, over the same domain code as the API
    # (V1::LibraryRecipesController), mirroring LibraryExercisesController:
    #   GET    /admin/panel/library/recipes                 list (search + filters, Turbo Frame)
    #   GET    /admin/panel/library/recipes/new             form
    #   POST   /admin/panel/library/recipes                 Library::SaveItem.create (+ ingredients)
    #   GET    /admin/panel/library/recipes/:id/edit        form (own recipes only)
    #   PATCH  /admin/panel/library/recipes/:id             Library::SaveItem.update (+ ingredients)
    #   DELETE /admin/panel/library/recipes/:id             Library::DestroyItem (in use → alert)
    #   POST   /admin/panel/library/recipes/:id/duplicate   Library::DuplicateItem → the copy's form
    #   PUT|DELETE /admin/panel/library/recipes/:id/favorite
    # Scope first (another organization's recipe or a global draft → 404),
    # then authorize with LibraryItemPolicy (→ 403 page). The macros are
    # always computed from the ingredients on save, never sent by the form.
    class LibraryRecipesController < BaseController
      PERMITTED = [ :name, :base_servings, :instructions, :image_url, :status, { tags: [] } ].freeze
      MACRO_FILTERS = [ :kcal_min, :kcal_max, :protein_min ].freeze
      FILTERS = [ :q, :status, :origin, :favorites, :meal_type, *MACRO_FILTERS,
                  { tags: [], exclude_allergens: [] } ].freeze
      INGREDIENT_FIELDS = %i[food_id quantity_g note].freeze

      helper_method :library_policy

      def index
        authorize context, :index?
        @filters = filter_params
        @recipes = ::Library::RecipesQuery.new(organization: current_organization, user: panel_actor)
                                          .call(query_filters).to_a
        @favorite_ids = ::Library::Favorites.ids_for(panel_author, @recipes)
        @library_empty = @recipes.empty? && !Recipe.library_for(current_organization).exists?
        # Searching and filtering only swap the list's Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      def new
        authorize context, :create?
        @recipe = Recipe.new(status: "draft", base_servings: 1)
        @ingredient_rows = []
        @can_set_status = library_policy(context(nil, status: "published")).create?
      end

      def create
        authorize context(nil, status: recipe_params[:status]), :create?
        @can_set_status = library_policy(context(nil, status: "published")).create?
        recipe = ::Library::SaveItem.create(Recipe, organization: current_organization, user: panel_author,
                                                    attributes: recipe_params, ingredients: ingredients)
        audit_resource(recipe)
        redirect_to backoffice_panel_library_recipes_path, status: :see_other,
                                                           notice: t("backoffice.panel.library.flash.created", name: recipe.name)
      rescue ActiveRecord::RecordInvalid => e
        @recipe = invalid_recipe(e)
        @ingredient_rows = submitted_rows
        render :new, status: :unprocessable_content
      end

      def edit
        authorize context(recipe), :update?
        @can_set_status = can_set_status?(recipe)
        @ingredient_rows = saved_rows
      end

      def update
        authorize context(recipe, status: recipe_params[:status]), :update?
        audit_resource(recipe)
        @can_set_status = can_set_status?(recipe)
        ::Library::SaveItem.update(recipe, attributes: recipe_params, ingredients: ingredients)
        redirect_to backoffice_panel_library_recipes_path, status: :see_other,
                                                           notice: t("backoffice.panel.library.flash.updated", name: recipe.name)
      rescue ActiveRecord::RecordInvalid => e
        @recipe = invalid_recipe(e)
        @ingredient_rows = submitted_rows
        render :edit, status: :unprocessable_content
      end

      def destroy
        authorize context(recipe), :destroy?
        audit_resource(recipe)
        if ::Library::DestroyItem.call(recipe)
          redirect_to backoffice_panel_library_recipes_path, status: :see_other,
                                                             notice: t("backoffice.panel.library.flash.destroyed", name: recipe.name)
        else
          skip_support_audit! # In use: nothing was deleted.
          redirect_to edit_backoffice_panel_library_recipe_path(recipe), status: :see_other,
                                                                         alert: t("backoffice.panel.library.recipes.flash.in_use")
        end
      end

      def duplicate
        authorize context(recipe), :duplicate?
        copy = ::Library::DuplicateItem.call(recipe, organization: current_organization, user: panel_author)
        audit_resource(copy)
        redirect_to edit_backoffice_panel_library_recipe_path(copy), status: :see_other,
                                                                      notice: t("backoffice.panel.library.flash.duplicated")
      end

      def favorite
        toggle_favorite(true)
      end

      def unfavorite
        toggle_favorite(false)
      end

      private

      # Out of this organization's library (another organization's recipe, a
      # global draft) is 404.
      def recipe
        @recipe ||= Recipe.library_for(current_organization).find(params[:id])
      end

      def context(item = nil, status: nil)
        LibraryItemPolicy::Context.new(organization: current_organization, item: item, status: status)
      end

      def library_policy(record)
        LibraryItemPolicy.new(panel_actor, record)
      end

      # The status control is shown only to who may change it either way
      # (owner; coach on their own recipes). Read before the form's values
      # are assigned, so a 422 re-render keeps the same controls.
      def can_set_status?(item)
        Catalogable::STATUSES.all? { |status| library_policy(context(item, status: status)).update? }
      end

      # The row's star is swapped in place (Turbo Stream); without Turbo, back
      # to the list with the same filters.
      # Favorites belong to a person: none in support mode (403, no write).
      def toggle_favorite(on)
        authorize context(recipe), :favorite?
        return forbidden if support_mode?

        on ? ::Library::Favorites.add(panel_author, recipe) : ::Library::Favorites.remove(panel_author, recipe)
        @favorite = on
        @filters = filter_params
        respond_to do |format|
          format.turbo_stream { render :favorite }
          format.html { redirect_to backoffice_panel_library_recipes_path(@filters), status: :see_other }
        end
      end

      # The empty value of the tag chips (to clear them all) is dropped here.
      def recipe_params
        @recipe_params ||= begin
          permitted = params.expect(recipe: PERMITTED)
          permitted[:tags] = permitted[:tags].compact_blank if permitted.key?(:tags)
          permitted
        end
      end

      # The form always sends `recipe[foods][]` (an empty sentinel first, then
      # one hash per row), so an emptied list reaches Library::SaveItem as []
      # and clears the ingredients; nil (no `foods` key at all) keeps them.
      # Anything malformed stays non-Hash, so Library::ReplaceIngredients
      # rejects it (422), as in the API.
      def ingredients
        return @ingredients if defined?(@ingredients)

        raw = params[:recipe].is_a?(ActionController::Parameters) ? params[:recipe][:foods] : nil
        @ingredients =
          if raw.nil? then nil
          elsif !raw.is_a?(Array) then [ raw ]
          else
            raw.compact_blank.map do |row|
              row.is_a?(ActionController::Parameters) ? row.permit(*INGREDIENT_FIELDS).to_h : row
            end
          end
      end

      # The recipe of a failed save. A row's own validation (a quantity
      # that isn't positive) raises on the RecipeFood: its error is moved to
      # the recipe so the form shows it.
      def invalid_recipe(error)
        record = error.record
        return record if record.is_a?(Recipe)

        record.recipe.tap do |invalid|
          invalid.errors.add(:foods, t("backoffice.panel.library.recipes.form.ingredients.invalid_quantity"))
        end
      end

      # Saved ingredients, in the order they were added.
      def saved_rows
        recipe.recipe_foods.includes(:food).order(:created_at, :id).to_a
      end

      # The submitted rows (unsaved) for a 422 re-render; rows whose food
      # isn't in this organization's library are dropped.
      def submitted_rows
        rows = Array(ingredients).select { |row| row.is_a?(Hash) }.map(&:with_indifferent_access)
        ids = rows.map { |row| row[:food_id].to_s.downcase }.compact_blank.uniq
        foods = Food.library_for(current_organization).where(id: ids).index_by(&:id)
        rows.filter_map do |row|
          food = foods[row[:food_id].to_s.downcase]
          RecipeFood.new(food: food, quantity_g: row[:quantity_g], note: row[:note]) if food
        end
      end

      def filter_params
        params.permit(*FILTERS).to_h.symbolize_keys.compact_blank
      end

      # The query takes the macro filters as numbers and lists as arrays;
      # `meal_type` (franja) only for a known meal type.
      def query_filters
        filters = @filters.dup
        filters.delete(:meal_type) unless Meal::TYPES.include?(filters[:meal_type])
        filters
      end

      # A global recipe is visible but read-only: say so and offer the copy
      # instead of the generic 403 page.
      def forbidden(error = nil)
        record = error&.record
        return super() unless record.is_a?(LibraryItemPolicy::Context) && record.item&.global?

        @recipe = record.item
        @ingredient_rows = saved_rows
        render :read_only, status: :forbidden
      end
    end
  end
end
