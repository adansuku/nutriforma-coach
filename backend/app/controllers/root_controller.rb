# frozen_string_literal: true

# App root: staff to the dashboard, organization members to the coach panel
# (NUTRI-073), everyone else to the admin login.
class RootController < WebController
  def index
    if request.env["warden"]&.authenticate(scope: :admin)
      redirect_to backoffice_dashboard_path
    elsif current_coach
      redirect_to backoffice_panel_root_path
    else
      redirect_to new_admin_session_path
    end
  end
end
