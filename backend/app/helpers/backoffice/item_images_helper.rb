# frozen_string_literal: true

module Backoffice
  # Display helpers of the AI images of recipes and exercises (NUTRI-058),
  # shared by the coach panel (`area` :panel) and staff (`area` :staff, the
  # global catalog): where each action lives, what the actor may do and the
  # labels of a draft. Texts come from i18n (`backoffice.item_images.*`).
  module ItemImagesHelper
    ITEM_IMAGES_SCOPE = "backoffice.item_images"

    def item_image_area
      backoffice_area == :staff ? :staff : :panel
    end

    # Who the services act for: the coach / SupportActor, or the Admin.
    def item_image_actor
      item_image_area == :staff ? current_admin : panel_actor
    end

    # The organization whose items the actor works on (nil: the global catalog).
    def item_image_organization
      item_image_area == :staff ? nil : current_organization
    end

    # "exercises" | "recipes", the `:kind` of the routes.
    def item_image_kind_param(item_or_kind)
      kind = item_or_kind.is_a?(String) ? item_or_kind : item_or_kind.class.name.underscore
      kind.pluralize
    end

    def item_images_path_for(area)
      area == :staff ? backoffice_item_images_path : backoffice_panel_item_images_path
    end

    def item_image_path_for(generation, area)
      area == :staff ? backoffice_item_image_path(generation) : backoffice_panel_item_image_path(generation)
    end

    def approve_item_image_path_for(generation, area)
      area == :staff ? backoffice_approve_item_image_path(generation) : backoffice_panel_approve_item_image_path(generation)
    end

    def discard_item_image_path_for(generation, area)
      area == :staff ? backoffice_discard_item_image_path(generation) : backoffice_panel_discard_item_image_path(generation)
    end

    def approve_all_item_images_path_for(area)
      area == :staff ? backoffice_approve_all_item_images_path : backoffice_panel_approve_all_item_images_path
    end

    def progress_item_images_path_for(area)
      area == :staff ? backoffice_progress_item_images_path : backoffice_panel_progress_item_images_path
    end

    def create_item_image_path_for(item, area)
      kind = item_image_kind_param(item)
      area == :staff ? backoffice_create_item_image_path(kind, item) : backoffice_panel_create_item_image_path(kind, item)
    end

    def new_item_image_batch_path_for(kind, area, **filters)
      if area == :staff
        backoffice_new_item_image_batch_path(item_image_kind_param(kind), **filters)
      else
        backoffice_panel_new_item_image_batch_path(item_image_kind_param(kind), **filters)
      end
    end

    def item_image_batch_path_for(kind, area, **filters)
      if area == :staff
        backoffice_item_image_batch_path(item_image_kind_param(kind), **filters)
      else
        backoffice_panel_item_image_batch_path(item_image_kind_param(kind), **filters)
      end
    end

    def item_edit_path_for(item, area, anchor: nil)
      case [ area, item ]
      in [ :staff, Exercise ] then edit_backoffice_exercise_path(item, anchor: anchor)
      in [ :staff, Recipe ] then edit_backoffice_recipe_path(item, anchor: anchor)
      in [ _, Exercise ] then edit_backoffice_panel_library_exercise_path(item, anchor: anchor)
      else edit_backoffice_panel_library_recipe_path(item, anchor: anchor)
      end
    end

    def item_list_path_for(kind, area, **filters)
      case [ area, kind.to_s ]
      in [ :staff, "exercise" ] then backoffice_exercises_path(**filters)
      in [ :staff, _ ] then backoffice_recipes_path(**filters)
      in [ _, "exercise" ] then backoffice_panel_library_exercises_path(**filters)
      else backoffice_panel_library_recipes_path(**filters)
      end
    end

    def item_images_style_path_for(area)
      image_styles_path_for(area)
    end

    # Header buttons of the library lists: may the actor generate for some of
    # the items of `kind` (per its role)?
    def item_images_can_generate?
      Images::Access.generate_reach(item_image_actor, item_image_organization).present?
    end

    # Drafts waiting for review: the badge of «Borradores de imagen».
    def pending_image_drafts_count
      @pending_image_drafts_count ||= begin
        scope = ImageGeneration.pending_review.where(status: "succeeded")
        item_image_organization ? scope.for_organization(item_image_organization).count : scope.global.count
      end
    end

    def item_image_panel(item)
      @item_image_panels ||= {}
      @item_image_panels[item] ||= Images::ItemPanel.new(item: item, actor: item_image_actor)
    end

    # The edit screen shows the panel to who may generate, or when the item
    # already has generations (so an assistant still sees the drafts).
    def item_images_visible?(item)
      panel = item_image_panel(item)
      panel.generate_reach? || panel.generations.any?
    end

    # The review state of a succeeded draft, else the generation's status.
    def item_image_state_label(generation)
      if generation.status == "succeeded" && generation.review_status
        t("images.review_statuses.#{generation.review_status}")
      else
        image_status_label(generation.status)
      end
    end

    def item_image_state_tone(generation)
      return ai_status_tone(generation.status) unless generation.status == "succeeded"

      generation.review_status == "pending" ? "ai-status-pending" : "ai-status-done"
    end

    def can_review_item_image?(generation)
      item = generation.sample
      item.present? && Images::Access.can_review?(item_image_actor, item)
    end

    def item_image_batch_title(batch_id, generations)
      return t("#{ITEM_IMAGES_SCOPE}.drafts.loose") if batch_id.nil?

      t("#{ITEM_IMAGES_SCOPE}.drafts.batch", date: backoffice_datetime(generations.first.created_at), count: generations.size)
    end
  end
end
