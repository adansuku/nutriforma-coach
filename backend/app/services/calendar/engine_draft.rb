# frozen_string_literal: true

module Calendar
  # Writes one week of the rules engine for a client as a calendar operation
  # (NUTRI-048, kind "engine_draft"): the coach starts from the engine's
  # proposal and edits it after. The generators only build the draft
  # (GenerateTrainingPlan#draft / GenerateNutritionPlan#draft: injuries,
  # diet and allergies are respected as in a generated plan); this writes it
  # through Calendar::Writer, so it is undoable.
  #
  #   starts_on → draft day N goes to starts_on + N - 1;
  #   scope     → all (default) | training | nutrition;
  #   mode      → replace (default): the 7 dates of the scope are cleared
  #               first (completed items stay); append adds after them.
  # Rows and the plans it creates get origin "engine"; a nutrition plan it
  # creates gets the draft's targets.
  #
  # → Calendar::Result: operation (nil for a dry run) and report
  #   { conflicts:, warnings: (unfilled_meal: a slot without an eligible
  #   recipe), blocked: [], kept:, counts: }.
  # Errors: ActiveRecord::RecordNotFound (link of another organization);
  # Calendar::Error client_not_active, invalid_dates, invalid_scope,
  # invalid_mode, profile_required, unsupported_sport, nothing_to_draft.
  class EngineDraft
    include ClientLock

    LENGTH = Rules::PlanCalendar::LENGTH
    DEFAULT_SERVINGS = 1.0

    def initialize(organization:, coach_client:, performed_by:, starts_on:, scope: nil, mode: nil, dry_run: false)
      @organization = organization
      @coach_client = coach_client
      @performed_by = performed_by
      @dry_run = dry_run
      @starts_on = Params.date!(starts_on)
      @scope = Params.scope!(scope)
      @mode = Params.mode!(mode)
    end

    def call
      ensure_client!(@organization, @coach_client)
      raise Error, :profile_required unless client.profile

      sessions = kinds.include?(:session) ? session_drafts : []
      meals = kinds.include?(:meal) ? meal_drafts : []
      raise Error, :nothing_to_draft if sessions.empty? && meals.empty?

      with_client_lock(@organization, @coach_client, rollback: @dry_run) { write(sessions, meals) }
    end

    private

    def client
      @coach_client.client
    end

    def kinds
      Params.kinds(@scope)
    end

    def dates
      (@starts_on..(@starts_on + (LENGTH - 1))).to_a
    end

    def date_of(day)
      @starts_on + (day - 1)
    end

    def session_drafts
      GenerateTrainingPlan.new(client).draft.sessions.map do |session|
        SessionDraft.new(date: date_of(session.day),
                         attributes: { type: session.type, duration_minutes: session.duration_minutes },
                         exercises: session.exercises.map(&:to_h))
      end
    rescue GenerateTrainingPlan::UnsupportedSport => e
      raise Error.new(:unsupported_sport, sport: Sport.name_for(e.sport))
    end

    def meal_drafts
      @nutrition = GenerateNutritionPlan.new(client).draft
      @nutrition.meals.map do |meal|
        MealDraft.new(date: date_of(meal.day),
                      attributes: { recipe_id: meal.recipe_id, type: meal.type, servings: DEFAULT_SERVINGS })
      end
    end

    def nutrition_targets
      return nil unless @nutrition

      { target_kcal: @nutrition.target_kcal, protein: @nutrition.protein_g, carbs: @nutrition.carbs_g,
        fat: @nutrition.fat_g }
    end

    def write(sessions, meals)
      operation = CalendarOperation.create!(organization: @organization, client: client, performed_by: @performed_by,
                                            kind: "engine_draft", mode: @mode, starts_on: dates.first, ends_on: dates.last)
      items = DatedItems.new(client: client, from: dates.first, to: dates.last)
      conflicts = Conflicts.on_dates(items: items, session_dates: kinds.include?(:session) ? dates : [],
                                     meal_dates: kinds.include?(:meal) ? dates : [])
      writer = Writer.new(operation: operation, client: client, origin: "engine", items: items,
                          nutrition_targets: nutrition_targets)
      writer.clear(dates, kinds) if @mode == "replace"
      writer.write(sessions, meals, replace: false)
      operation.update!(payload: writer.payload.merge("options" => options_payload))
      Result.new(operation: (operation unless @dry_run),
                 report: { conflicts: conflicts, warnings: unfilled_warnings, blocked: [], kept: writer.kept,
                           counts: writer.counts })
    end

    def unfilled_warnings
      return [] unless @nutrition

      @nutrition.unfilled_meals.map do |slot|
        date = date_of(slot.day)
        { code: "unfilled_meal", date: date, meal_type: slot.type,
          message: I18n.t("calendar.warnings.unfilled_meal", meal_type: I18n.t("calendar.meal_types.#{slot.type}"),
                                                             date: date.iso8601) }
      end
    end

    def options_payload
      { "starts_on" => @starts_on.iso8601, "scope" => @scope, "mode" => @mode }
    end
  end
end
