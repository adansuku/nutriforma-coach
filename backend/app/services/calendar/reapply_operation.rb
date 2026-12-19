# frozen_string_literal: true

module Calendar
  # Reapplies an apply (or reapply) operation with the block's CURRENT
  # content (NUTRI-048): the explicit way to bring block edits into a plan
  # (applying is a snapshot otherwise). Same dates and options as the
  # original (its payload "options"):
  #   - the rows it created that still exist and are not completed are
  #     removed (snapshot, so this is undoable too);
  #   - the block's current drafts are added after what the dates hold,
  #     except on a date where one of its sessions was completed (and, for
  #     meals, a date and type with a completed meal): history stays;
  #   - rows other operations or edits put on those dates are not touched.
  # Writes a new operation kind "reapply" (reapplied_from ← the original).
  #
  # → Calendar::Result: the new operation and report { warnings:, blocked: [],
  #   kept:, counts: }.
  # Errors: ActiveRecord::RecordNotFound (link or operation out of reach);
  # Calendar::Error client_not_active, engine_plans_enabled, not_reapplicable
  # (not an apply, undone, already reapplied by a not-undone reapply — only
  # the latest link of the chain — or its block is gone, or is a global
  # template no longer published), allergen_conflict,
  # nothing_to_apply.
  class ReapplyOperation
    include ClientLock

    def initialize(organization:, coach_client:, operation:, performed_by:)
      @organization = organization
      @coach_client = coach_client
      @operation = operation
      @performed_by = performed_by
    end

    def call
      ensure_client!(@organization, @coach_client)
      ensure_operation!
      expansion = BlockExpansion.new(block: block, options: ApplyOptions.from_payload(@operation.payload["options"]))
      checks = BlockChecks.new(profile: client.profile, recipes: expansion.recipes, sports: expansion.sports)
      checks.refuse_blocked!

      with_client_lock(@organization, @coach_client) do
        raise Error, :not_reapplicable unless @operation.reload.reapplicable?

        write(expansion, checks)
      end
    end

    private

    def client
      @coach_client.client
    end

    def block
      @operation.block
    end

    def created
      @operation.payload.fetch("created", {})
    end

    def ensure_operation!
      in_reach = @operation.organization_id == @organization.id && @operation.client_id == @coach_client.client_id
      raise ActiveRecord::RecordNotFound unless in_reach
      raise Error, :not_reapplicable unless @operation.reapplicable? && block&.in_library_of?(@organization)
    end

    def write(expansion, checks)
      dates = expansion.dates + DatedItems.dates_of(session_ids: created["sessions"], meal_ids: created["meals"])
      raise Error, :nothing_to_apply if dates.empty?

      operation = CalendarOperation.create!(organization: @organization, client: client, performed_by: @performed_by,
                                            kind: "reapply", block: block, reapplied_from: @operation,
                                            mode: expansion.options.mode, starts_on: expansion.starts_on,
                                            ends_on: expansion.ends_on)
      items = DatedItems.new(client: client, from: dates.min, to: dates.max)
      writer = Writer.new(operation: operation, client: client, origin: "coach", items: items)
      skip = ReappliedRows.new(items, created).replace_with(writer)
      writer.write(expansion.sessions.reject { |draft| skip.session?(draft) },
                   expansion.meals.reject { |draft| skip.meal?(draft) }, replace: false)
      operation.update!(payload: writer.payload.merge("options" => expansion.options.to_payload))
      Result.new(operation: operation, report: { warnings: checks.warnings, blocked: [], kept: writer.kept,
                                                 counts: writer.counts })
    end
  end
end
