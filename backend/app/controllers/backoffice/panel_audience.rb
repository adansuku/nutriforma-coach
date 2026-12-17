# frozen_string_literal: true

module Backoffice
  # Routing constraint: does this request belong to the coach panel? A signed-in
  # coach always does; staff only under /admin/panel with an existing
  # organization open in support mode.
  module PanelAudience
    PANEL_PATH = %r{\A/admin/panel(/|\z)}

    def self.matches?(request)
      warden = request.env["warden"]
      return true if warden.user(:coach)
      return false unless PANEL_PATH.match?(request.path) && warden.authenticate(scope: :admin)

      Organization.exists?(id: request.session[SupportSession::KEY])
    end
  end
end
