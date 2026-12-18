# frozen_string_literal: true

module Backoffice
  # Display helpers of AI generation (NUTRI-055), shared by the coach panel
  # («IA») and the staff review page: the brief form's options, a
  # generation card's summary chips and where each draft is edited. Every
  # label comes from i18n; value labels reuse `backoffice.values.*`.
  module AiHelper
    AI_SCOPE = "backoffice.ai"
    # The kinds as the segmented control shows them, with their nav icon.
    AI_KIND_ICONS = { "exercise" => :exercises, "recipe" => :recipes }.freeze
    STATUS_TONES = {
      "queued" => "ai-status-pending", "running" => "ai-status-pending",
      "succeeded" => "ai-status-done", "partial" => "ai-status-partial", "failed" => "ai-status-failed"
    }.freeze

    def ai_kind_icon(kind)
      AI_KIND_ICONS.fetch(kind, :ai)
    end

    def ai_sport_options
      Sport.active.ordered.map { |sport| [ sport.name, sport.key ] }
    end

    def ai_level_options
      Exercise::LEVELS.map { |level| [ value_label(:level, level), level ] }
    end

    def ai_equipment_options
      Profile::EQUIPMENTS.map { |equipment| [ value_label(:equipment, equipment), equipment ] }
    end

    def ai_meal_type_options
      Recipe::MEAL_TAGS.map { |meal| [ value_label(:recipe_tag, meal), meal ] }
    end

    def ai_diet_label(diet)
      value_label(:recipe_tag, diet)
    end

    def ai_allergen_label(allergen)
      t("backoffice.panel.common.values.allergy.#{allergen}", default: allergen.to_s)
    end

    # "5 recetas", "1 ejercicio".
    def ai_generation_title(generation)
      t("#{AI_SCOPE}.card.title.#{generation.kind}", count: generation.count)
    end

    def ai_status_label(status)
      t("ai.statuses.#{status}")
    end

    def ai_status_tone(status)
      STATUS_TONES.fetch(status, "ai-status-pending")
    end

    # Who asked: the coach's name, or the Nutriforma team (staff, also in
    # support mode).
    def ai_generation_author(generation)
      return generation.user.name if generation.user

      t("#{AI_SCOPE}.card.by_staff") if generation.admin_id
    end

    # The brief as short chips, only the fields that apply to its kind:
    # exercises → sport, level, material; recipes → meal, diets, excluded
    # allergens (and the sport, when given). The goal closes both.
    def ai_brief_chips(generation)
      brief = generation.brief.to_h
      chips = generation.kind == "exercise" ? exercise_brief_chips(brief) : recipe_brief_chips(brief)
      chips << brief["goal"] if brief["goal"].present?
      chips.compact_blank
    end

    def ai_brief_notes(generation)
      generation.brief.to_h["notes"].presence
    end

    # The reasons a candidate was rejected, translated and joined.
    def ai_rejection_reasons(rejection)
      Array(rejection["reasons"]).map do |code|
        t("ai.rejection_reasons.#{code}", default: t("ai.rejection_reasons.invalid_item"))
      end.uniq.to_sentence
    end

    # A rejected candidate has no name when the AI returned garbage.
    def ai_rejection_name(rejection)
      rejection["name"].presence || t("#{AI_SCOPE}.card.unnamed", number: rejection["index"].to_i + 1)
    end

    def ai_error_message(generation)
      t("ai.error_codes.#{generation.error_code || 'client_error'}")
    end

    # Where a draft is reviewed: the coach's library editor, or the staff
    # catalog editor for global content.
    def ai_item_edit_path(item, area)
      if area == :staff
        item.is_a?(Recipe) ? edit_backoffice_recipe_path(item) : edit_backoffice_exercise_path(item)
      else
        item.is_a?(Recipe) ? edit_backoffice_panel_library_recipe_path(item) : edit_backoffice_panel_library_exercise_path(item)
      end
    end

    def ai_generation_path(generation, area)
      area == :staff ? backoffice_ai_review_generation_path(generation) : backoffice_panel_ai_generation_path(generation)
    end

    # The "IA" badge of an AI-generated library item.
    def ai_badge(classes: nil)
      tag.span(t("#{AI_SCOPE}.badge"), class: [ "library-tag ai-badge", classes ], title: t("#{AI_SCOPE}.badge_title"))
    end

    # Coach panel only: may the actor ask the AI for library drafts?
    def ai_can_generate?
      AiGenerationPolicy.new(panel_actor, current_organization).create?
    end

    # Percentage of the monthly quota used, 0–100 (for the meter's bar).
    def ai_quota_percent(quota)
      return 0 if quota.unlimited? || quota.limit.to_i <= 0

      [ (quota.used * 100.0 / quota.limit).round, 100 ].min
    end

    private

    def exercise_brief_chips(brief)
      [
        (Sport.name_for(brief["sport"]) if brief["sport"].present?),
        value_label(:level, brief["level"]),
        value_label(:equipment, brief["equipment"])
      ]
    end

    def recipe_brief_chips(brief)
      [
        value_label(:recipe_tag, brief["meal_type"]),
        *Array(brief["diet"]).map { |diet| ai_diet_label(diet) },
        *Array(brief["excluded_allergens"]).map do |allergen|
          t("#{AI_SCOPE}.card.without", allergen: ai_allergen_label(allergen))
        end,
        (Sport.name_for(brief["sport"]) if brief["sport"].present?)
      ]
    end
  end
end
