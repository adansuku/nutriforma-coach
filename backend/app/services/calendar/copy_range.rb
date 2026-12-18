# frozen_string_literal: true

module Calendar
  # Copies a range of a client's calendar to one or more dates (NUTRI-048):
  # "duplicate week" is `targets: [from + 7]`, "copy week to…" any list.
  # The item on `from + n` goes to `target + n`, for each target.
  #
  #   from / to → source range, inclusive, at most MAX_SPAN_DAYS days;
  #   targets   → 1..MAX_TARGETS start dates;
  #   scope     → all (default) | training | nutrition;
  #   mode      → replace (default): every target date of the scope is
  #               cleared first (completed items stay) so the target range
  #               mirrors the source; append adds after what it holds.
  # Copies are snapshots of the source rows (sessions with their exercises,
  # meals) and keep their `origin` and `source_block_id`. Sources are read
  # before anything is written, so source and target ranges may overlap.
  #
  # → Calendar::Result: operation (kind "copy"; nil for a dry run) and
  #   report { conflicts:, warnings: [], blocked: [], kept:, counts: }.
  # Errors: ActiveRecord::RecordNotFound (link of another organization);
  # Calendar::Error client_not_active, invalid_dates, until_before_start,
  # span_too_long, invalid_targets, invalid_scope, invalid_mode,
  # nothing_to_copy.
  class CopyRange
    include ClientLock

    MAX_SPAN_DAYS = 28
    MAX_TARGETS = 12
    SESSION_COLUMNS = %w[type name sport notes duration_minutes origin source_block_id allow_substitutions].freeze
    EXERCISE_COLUMNS = %w[exercise_id position sets reps rpe rest_seconds duration_seconds distance_m rounds intensity
                          notes metrics].freeze
    MEAL_COLUMNS = %w[recipe_id servings type time notes origin source_block_id allow_substitutions].freeze

    def initialize(organization:, coach_client:, performed_by:, from:, to:, targets:, scope: nil, mode: nil,
                   dry_run: false)
      @organization = organization
      @coach_client = coach_client
      @performed_by = performed_by
      @dry_run = dry_run
      @from = Params.date!(from)
      @to = Params.date!(to)
      @targets = parse_targets(targets)
      @scope = Params.scope!(scope)
      @mode = Params.mode!(mode)
      validate_range!
    end

    def call
      ensure_client!(@organization, @coach_client)
      result = with_client_lock(@organization, @coach_client, rollback: @dry_run) { write }
      # NUTRI-059: after the lock's transaction, never for a dry run.
      Notify::ToClient.call(link: @coach_client, kind: "plan_assigned", dedupe_key: "plan_assigned:#{result.operation.id}") if result.operation
      result
    end

    private

    def client
      @coach_client.client
    end

    def kinds
      Params.kinds(@scope)
    end

    def span
      (@to - @from).to_i
    end

    def target_dates
      @targets.flat_map { |target| (target..(target + span)).to_a }.uniq.sort
    end

    def parse_targets(value)
      targets = value.is_a?(Array) ? value : [ value ].compact
      raise Error.new(:invalid_targets, max: MAX_TARGETS) unless targets.size.between?(1, MAX_TARGETS)

      targets.map { |target| Params.date!(target) }.uniq.sort
    end

    def validate_range!
      raise Error, :until_before_start if @to < @from
      raise Error.new(:span_too_long, max_days: MAX_SPAN_DAYS) if span + 1 > MAX_SPAN_DAYS
    end

    def write
      dates = [ @from, @to, *target_dates ]
      items = DatedItems.new(client: client, from: dates.min, to: dates.max)
      sessions, meals = drafts(items)
      raise Error, :nothing_to_copy if sessions.empty? && meals.empty?

      operation = CalendarOperation.create!(organization: @organization, client: client, performed_by: @performed_by,
                                            kind: "copy", mode: @mode, starts_on: target_dates.first,
                                            ends_on: target_dates.last)
      conflicts = Conflicts.on_dates(items: items, session_dates: kinds.include?(:session) ? target_dates : [],
                                     meal_dates: kinds.include?(:meal) ? target_dates : [])
      writer = Writer.new(operation: operation, client: client, origin: "coach", items: items)
      writer.clear(target_dates, kinds) if @mode == "replace"
      writer.write(sessions, meals, replace: false)
      operation.update!(payload: writer.payload.merge("options" => options_payload))
      Result.new(operation: (operation unless @dry_run),
                 report: { conflicts: conflicts, warnings: [], blocked: [], kept: writer.kept, counts: writer.counts })
    end

    # Drafts of every source item for every target, built before writing.
    def drafts(items)
      sources = (@from..@to).map { |date| [ date, source_items(items, date) ] }
      sessions = []
      meals = []
      @targets.each do |target|
        sources.each do |date, (day_sessions, day_meals)|
          on = target + (date - @from).to_i
          sessions.concat(day_sessions.map { |session| session_draft(session, on) })
          meals.concat(day_meals.map { |meal| MealDraft.new(date: on, attributes: columns(meal, MEAL_COLUMNS)) })
        end
      end
      [ sessions, meals ]
    end

    def source_items(items, date)
      [ kinds.include?(:session) ? items.sessions_on(date).dup : [], kinds.include?(:meal) ? items.meals_on(date).dup : [] ]
    end

    def session_draft(session, date)
      SessionDraft.new(date: date, attributes: columns(session, SESSION_COLUMNS),
                       exercises: session.session_exercises.map { |row| columns(row, EXERCISE_COLUMNS) })
    end

    def columns(record, names)
      record.attributes.slice(*names).symbolize_keys
    end

    def options_payload
      { "from" => @from.iso8601, "to" => @to.iso8601, "targets" => @targets.map(&:iso8601), "scope" => @scope,
        "mode" => @mode }
    end
  end
end
