# frozen_string_literal: true

module Calendar
  # Shared guard of the calendar services (NUTRI-048):
  #   - the coach link must belong to the organization (else 404, the
  #     controller already scoped it) and be active (else
  #     Calendar::Error client_not_active);
  #   - the link must not have `engine_plans` on (else Calendar::Error
  #     engine_plans_enabled): the engine regenerates that client's weeks,
  #     so the coach turns it off to plan by hand. Every calendar write
  #     (operations and point edits) goes through this check; reads don't;
  #   - writes run in one transaction holding a row lock on the link, which
  #     serialises the operations on a client; the link is re-checked once
  #     locked. `rollback: true` (a dry run) undoes everything at the end
  #     and still returns the block's value. A savepoint is used, so a
  #     caller's transaction is never rolled back with it.
  module ClientLock
    private

    def ensure_client!(organization, coach_client)
      raise ActiveRecord::RecordNotFound unless coach_client.organization_id == organization.id
      raise Error, :client_not_active unless coach_client.active? && coach_client.client_id.present?
      raise Error, :engine_plans_enabled if coach_client.engine_plans
    end

    def with_client_lock(organization, coach_client, rollback: false)
      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        coach_client.lock!
        ensure_client!(organization, coach_client)
        result = yield
        raise ActiveRecord::Rollback if rollback
      end
      result
    end
  end
end
