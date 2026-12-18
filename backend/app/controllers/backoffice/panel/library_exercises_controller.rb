# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's exercise library (NUTRI-051): its own exercises plus
    # the published global catalog, over the same domain code as the API
    # (V1::LibraryItemsController / LibraryExercisesController):
    #   GET    /admin/panel/library/exercises                 list (search + filters, Turbo Frame)
    #   GET    /admin/panel/library/exercises/new             form
    #   POST   /admin/panel/library/exercises                 Library::SaveItem.create
    #   GET    /admin/panel/library/exercises/:id/edit        form (own items only)
    #   PATCH  /admin/panel/library/exercises/:id             Library::SaveItem.update
    #   DELETE /admin/panel/library/exercises/:id             Library::DestroyItem (in use → alert)
    #   POST   /admin/panel/library/exercises/:id/duplicate   Library::DuplicateItem → the copy's form
    #   PUT|DELETE /admin/panel/library/exercises/:id/favorite
    # Scope first (another organization's item or a global draft → 404), then
    # authorize with LibraryItemPolicy (→ 403 page).
    class LibraryExercisesController < BaseController
      PERMITTED = [ :name, :type, :muscle_group, :equipment, :sport, :level, :video_url, :instructions, :image_url,
                    :status, { metrics: [] } ].freeze
      FILTERS = [ :q, :status, :origin, :favorites, *::Library::ExercisesQuery::EXACT_FILTERS ].freeze

      helper_method :library_policy

      def index
        authorize context, :index?
        @filters = filter_params
        @exercises = ::Library::ExercisesQuery.new(organization: current_organization, user: panel_actor)
                                              .call(@filters).to_a
        @favorite_ids = ::Library::Favorites.ids_for(panel_author, @exercises)
        @library_empty = @exercises.empty? && !Exercise.library_for(current_organization).exists?
        # Searching and filtering only swap the list's Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      def new
        authorize context, :create?
        @exercise = Exercise.new(status: "draft")
        @can_set_status = library_policy(context(nil, status: "published")).create?
      end

      def create
        authorize context(nil, status: exercise_params[:status]), :create?
        @can_set_status = library_policy(context(nil, status: "published")).create?
        exercise = ::Library::SaveItem.create(Exercise, organization: current_organization, user: panel_author,
                                                        attributes: exercise_params)
        audit_resource(exercise)
        redirect_to backoffice_panel_library_exercises_path, status: :see_other,
                                                             notice: t("backoffice.panel.library.flash.created", name: exercise.name)
      rescue ActiveRecord::RecordInvalid => e
        @exercise = e.record
        render :new, status: :unprocessable_content
      end

      def edit
        authorize context(exercise), :update?
        @can_set_status = can_set_status?(exercise)
      end

      def update
        authorize context(exercise, status: exercise_params[:status]), :update?
        audit_resource(exercise)
        @can_set_status = can_set_status?(exercise)
        ::Library::SaveItem.update(exercise, attributes: exercise_params)
        redirect_to backoffice_panel_library_exercises_path, status: :see_other,
                                                             notice: t("backoffice.panel.library.flash.updated", name: exercise.name)
      rescue ActiveRecord::RecordInvalid
        render :edit, status: :unprocessable_content
      end

      def destroy
        authorize context(exercise), :destroy?
        audit_resource(exercise)
        if ::Library::DestroyItem.call(exercise)
          redirect_to backoffice_panel_library_exercises_path, status: :see_other,
                                                               notice: t("backoffice.panel.library.flash.destroyed", name: exercise.name)
        else
          skip_support_audit! # In use: nothing was deleted.
          redirect_to edit_backoffice_panel_library_exercise_path(exercise), status: :see_other,
                                                                             alert: t("backoffice.panel.library.flash.in_use")
        end
      end

      def duplicate
        authorize context(exercise), :duplicate?
        copy = ::Library::DuplicateItem.call(exercise, organization: current_organization, user: panel_author)
        audit_resource(copy)
        redirect_to edit_backoffice_panel_library_exercise_path(copy), status: :see_other,
                                                                        notice: t("backoffice.panel.library.flash.duplicated")
      end

      def favorite
        toggle_favorite(true)
      end

      def unfavorite
        toggle_favorite(false)
      end

      private

      # Out of this organization's library (another organization's item, a
      # global draft) is 404.
      def exercise
        @exercise ||= Exercise.library_for(current_organization).find(params[:id])
      end

      def context(item = nil, status: nil)
        LibraryItemPolicy::Context.new(organization: current_organization, item: item, status: status)
      end

      def library_policy(record)
        LibraryItemPolicy.new(panel_actor, record)
      end

      # The status control is shown only to who may change it either way
      # (owner; coach on their own items). Read before the form's values are
      # assigned, so a 422 re-render keeps the same controls.
      def can_set_status?(item)
        Catalogable::STATUSES.all? { |status| library_policy(context(item, status: status)).update? }
      end

      # The row's star is swapped in place (Turbo Stream); without Turbo, back
      # to the list with the same filters.
      # Favorites belong to a person: none in support mode (403, no write).
      def toggle_favorite(on)
        authorize context(exercise), :favorite?
        return forbidden if support_mode?

        on ? ::Library::Favorites.add(panel_author, exercise) : ::Library::Favorites.remove(panel_author, exercise)
        @favorite = on
        @filters = filter_params
        respond_to do |format|
          format.turbo_stream { render :favorite }
          format.html { redirect_to backoffice_panel_library_exercises_path(@filters), status: :see_other }
        end
      end

      # Hidden metric chips are disabled in the form; the empty value of
      # collection_check_boxes (to clear them all) is dropped here.
      def exercise_params
        @exercise_params ||= begin
          permitted = params.expect(exercise: PERMITTED)
          permitted[:metrics] = permitted[:metrics].compact_blank if permitted.key?(:metrics)
          permitted
        end
      end

      def filter_params
        params.permit(*FILTERS).to_h.symbolize_keys.compact_blank
      end

      # A global exercise is visible but read-only: say so and offer the copy
      # instead of the generic 403 page.
      def forbidden(error = nil)
        record = error&.record
        return super() unless record.is_a?(LibraryItemPolicy::Context) && record.item&.global?

        @exercise = record.item
        render :read_only, status: :forbidden
      end
    end
  end
end
