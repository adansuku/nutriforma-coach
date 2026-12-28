# frozen_string_literal: true

module Calendar
  # Undoes the latest not-undone calendar operation of a client in the
  # organization (NUTRI-048). A stack: undoing again goes one further back.
  # Calendar::Revert does the work; the operation gets `undone_at`. Point
  # edits are not operations: undoing an apply removes its rows even if
  # they were edited after.
  #
  # → Calendar::Result: the undone operation and the report of Revert.
  # Errors: ActiveRecord::RecordNotFound (link of another organization);
  # Calendar::Error client_not_active, nothing_to_undo.
  class UndoOperation
    include ClientLock

    def initialize(organization:, coach_client:, performed_by: nil)
      @organization = organization
      @coach_client = coach_client
      @performed_by = performed_by
    end

    def call
      ensure_client!(@organization, @coach_client)
      with_client_lock(@organization, @coach_client) do
        operation = latest or raise Error, :nothing_to_undo

        report = Revert.new(operation).call
        operation.update!(undone_at: Time.current)
        Result.new(operation: operation, report: report)
      end
    end

    private

    def latest
      CalendarOperation.where(organization: @organization, client_id: @coach_client.client_id)
                       .not_undone.latest_first.first
    end
  end
end
