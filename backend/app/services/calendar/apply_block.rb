# frozen_string_literal: true

module Calendar
  # Applies a block to real dates of a client's plans (NUTRI-048), as a
  # snapshot with trace (origin "coach", source_block_id), in one call:
  # a session, a training week or program, a meal, a nutrition day or week,
  # laid once from `starts_on` or repeated up to `until_on`, optionally only
  # on some `weekdays` (Calendar::ApplyOptions, Calendar::BlockExpansion).
  #
  #   mode "replace" removes what the block's dates had (Calendar::Writer;
  #   completed items stay), "append" adds after it. Draft or published
  #   blocks both apply (the coach applying is the human review).
  #
  # → Calendar::Result: operation (CalendarOperation kind "apply"; nil for a
  #   dry run) and report { conflicts:, warnings:, blocked:, kept:, counts: }.
  # `dry_run: true` writes nothing (everything is rolled back) and lists
  # allergen conflicts in `blocked` instead of failing.
  # The block is one of the organization or a published global template
  # (NUTRI-114).
  # Errors: ActiveRecord::RecordNotFound (link or block out of the
  # organization's reach); Calendar::Error client_not_active, allergen_conflict,
  # nothing_to_apply, meal_type_required, too_deep and the option errors.
  class ApplyBlock
    include ClientLock

    def initialize(organization:, coach_client:, block:, performed_by:, starts_on:, until_on: nil, weekdays: nil,
                   mode: "replace", dry_run: false, meal_type: nil)
      @organization = organization
      @coach_client = coach_client
      @block = block
      @performed_by = performed_by
      @dry_run = dry_run
      @options = ApplyOptions.parse(starts_on: starts_on, until_on: until_on, weekdays: weekdays, mode: mode,
                                    meal_type: meal_type)
    end

    def call
      ensure_client!(@organization, @coach_client)
      raise ActiveRecord::RecordNotFound unless @block.in_library_of?(@organization)

      expansion = BlockExpansion.new(block: @block, options: @options)
      raise Error, :nothing_to_apply if expansion.empty?

      checks = BlockChecks.new(profile: client.profile, recipes: expansion.recipes, sports: expansion.sports)
      checks.refuse_blocked! unless @dry_run
      result = with_client_lock(@organization, @coach_client, rollback: @dry_run) { write(expansion, checks) }
      # NUTRI-059: after the lock's transaction, never for a dry run.
      Notify::ToClient.call(link: @coach_client, kind: "plan_assigned", dedupe_key: "plan_assigned:#{result.operation.id}") if result.operation
      result
    end

    private

    def client
      @coach_client.client
    end

    def write(expansion, checks)
      operation = CalendarOperation.create!(organization: @organization, client: client, performed_by: @performed_by,
                                            kind: "apply", block: @block, mode: @options.mode,
                                            starts_on: expansion.starts_on, ends_on: expansion.ends_on)
      items = DatedItems.new(client: client, from: expansion.dates.min, to: expansion.dates.max)
      by_type = @block.kind == "meal"
      conflicts = Conflicts.call(items: items, sessions: expansion.sessions, meals: expansion.meals, meals_by_type: by_type)
      writer = Writer.new(operation: operation, client: client, origin: "coach", items: items)
      writer.write(expansion.sessions, expansion.meals, replace: @options.replace?, meals_by_type: by_type)
      operation.update!(payload: writer.payload.merge("options" => @options.to_payload))
      Result.new(operation: (operation unless @dry_run),
                 report: { conflicts: conflicts, warnings: checks.warnings, blocked: checks.blocked, kept: writer.kept,
                           counts: writer.counts })
    end
  end
end
