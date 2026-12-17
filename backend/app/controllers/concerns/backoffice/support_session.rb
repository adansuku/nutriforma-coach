# frozen_string_literal: true

module Backoffice
  # Staff support mode (NUTRI-075): the organization an Admin opened in the
  # coach panel lives in their session under KEY. Entering and leaving are
  # recorded as SupportEvents. Shared by the staff side (enter), the panel
  # (exit, writes) and the sign-in/out controller.
  module SupportSession
    KEY = :support_organization_id

    private

    def support_organization_id
      session[KEY]
    end

    def record_support_event(action, admin:, organization_id:, **attributes)
      SupportEvent.create!(admin: admin, organization_id: organization_id, action: action.to_s, **attributes)
    end

    # Ends support mode: clears the key and records `exit` for the
    # organization it pointed to, when it still exists.
    def end_support_session(admin)
      organization_id = session.delete(KEY)
      return if organization_id.blank? || admin.nil? || !Organization.exists?(id: organization_id)

      record_support_event(:exit, admin: admin, organization_id: organization_id)
    end
  end
end
