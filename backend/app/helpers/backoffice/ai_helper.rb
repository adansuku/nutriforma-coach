# frozen_string_literal: true

module Backoffice
  # Display helpers of AI generation (NUTRI-055, blocks NUTRI-056), shared by
  # the coach panel («IA») and the staff review page: the brief form's
  # options, a generation card's title, summary chips and warnings, and where
  # each draft is edited. Every label comes from i18n; value labels reuse
  # `backoffice.values.*` and `backoffice.panel.common.values.*`.
  module AiHelper
    AI_SCOPE = "backoffice.ai"
    # The kinds with their nav icon (segmented control and card icon).
    AI_KIND_ICONS = { "exercise" => :exercises, "recipe" => :recipes }.merge(
      AiGeneration::TRAINING_BLOCK_KINDS.index_with(:blocks), AiGeneration::NUTRITION_BLOCK_KINDS.index_with(:calendar)
    ).freeze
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

    def ai_injury_area_label(area)
      t("backoffice.panel.common.values.injury_area.#{area}", default: area.to_s)
    end

    # "5 recetas", "1 ejercicio"; a block from its brief: "Programa de 4
    # semanas · Trail", "Día de dieta · 2.200 kcal" (the kind's name when
    # the brief lacks the figures).
    def ai_generation_title(generation)
      fallback = t("#{AI_SCOPE}.card.title.#{generation.kind}", count: generation.count)
      return fallback unless generation.block?

      ai_block_title(generation.kind, generation.brief.to_h) || fallback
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
    # allergens (and the sport, when given); training blocks → days per
    # week (programs), level, material, minutes, injured areas; nutrition
    # blocks → meals, diets, excluded allergens. The client and the goal
    # close them. `client_names` maps coach_client ids to names (a client
    # out of reach is «Para un cliente»).
    def ai_brief_chips(generation, client_names: {})
      brief = generation.brief.to_h
      chips =
        case generation.kind
        when "exercise" then exercise_brief_chips(brief)
        when "recipe" then recipe_brief_chips(brief)
        else block_brief_chips(generation, brief)
        end
      chips << ai_client_chip(brief["client_id"], client_names) if brief["client_id"].present?
      chips << brief["goal"] if brief["goal"].present?
      chips.compact_blank
    end

    # A soft-rule warning of a block plan, translated with its params; an
    # unknown code or missing params read as a generic warning.
    def ai_warning_message(warning)
      unknown = t("#{AI_SCOPE}.card.review.unknown")
      text = t("ai.warnings.#{warning['code']}", **warning["params"].to_h.symbolize_keys, default: unknown)
      text.include?("%{") ? unknown : text
    rescue I18n::MissingInterpolationArgument
      unknown
    end

    # "4 semanas · 3 ejercicios nuevos" of a generated block: its direct
    # items (`count` from BlocksQuery.items_counts) and the library drafts
    # it needed (or that it only uses the library).
    def ai_block_summary(generation, count, new_items)
      parts = [ t("backoffice.panel.blocks.list.items.#{generation.block.kind}", count: count.to_i) ]
      key = generation.item_model == Recipe ? "recipe" : "exercise"
      parts << (new_items.positive? ? t("#{AI_SCOPE}.card.new_items.#{key}", count: new_items) : t("#{AI_SCOPE}.card.library_only"))
      parts.join(t("backoffice.panel.common.separator"))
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

    # The AI kind the blocks list's «Generar con IA» preselects for a tab:
    # the same kind, a diet day for meals (no AI meal blocks).
    def ai_block_kind_for(block_kind)
      AiGeneration::BLOCK_KINDS.include?(block_kind) ? block_kind : "nutrition_day"
    end

    # Coach panel only: may the actor open this AI block in the editor?
    def ai_block_editable?(block)
      context = LibraryItemPolicy::Context.new(organization: current_organization, item: block, status: nil)
      LibraryItemPolicy.new(panel_actor, context).update?
    end

    # Percentage of the monthly quota used, 0–100 (for the meter's bar).
    def ai_quota_percent(quota)
      return 0 if quota.unlimited? || quota.limit.to_i <= 0

      [ (quota.used * 100.0 / quota.limit).round, 100 ].min
    end

    private

    def ai_block_title(kind, brief)
      scope = "#{AI_SCOPE}.card.block_title"
      sport = Sport.name_for(brief["sport"]) if brief["sport"].present?
      case kind
      when "training_session" then (t("#{scope}.training_session", sport: sport) if sport)
      when "training_week" then (t("#{scope}.training_week", count: brief["days_per_week"], sport: sport) if sport && brief["days_per_week"])
      when "training_program" then (t("#{scope}.training_program", count: brief["weeks"], sport: sport) if sport && brief["weeks"])
      else (t("#{scope}.#{kind}", kcal: number_with_delimiter(brief["kcal"])) if brief["kcal"].present?)
      end
    end

    def block_brief_chips(generation, brief)
      scope = "#{AI_SCOPE}.card"
      return nutrition_block_chips(brief) if AiGeneration::NUTRITION_BLOCK_KINDS.include?(generation.kind)

      [
        (t("#{scope}.days_per_week", count: brief["days_per_week"]) if generation.kind == "training_program" && brief["days_per_week"]),
        value_label(:level, brief["level"]),
        value_label(:equipment, brief["equipment"]),
        (t("#{scope}.session_minutes", count: brief["session_minutes"]) if brief["session_minutes"].present?),
        *Array(brief["injury_areas"]).map { |area| t("#{scope}.injury", area: ai_injury_area_label(area)) }
      ]
    end

    def nutrition_block_chips(brief)
      [
        (t("#{AI_SCOPE}.card.meals_per_day", count: brief["meals_per_day"]) if brief["meals_per_day"].present?),
        *Array(brief["diet"]).map { |diet| ai_diet_label(diet) },
        *Array(brief["excluded_allergens"]).map do |allergen|
          t("#{AI_SCOPE}.card.without", allergen: ai_allergen_label(allergen))
        end
      ]
    end

    def ai_client_chip(client_id, client_names)
      name = client_names[client_id]
      name ? t("#{AI_SCOPE}.card.for_client", name: name) : t("#{AI_SCOPE}.card.for_a_client")
    end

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
