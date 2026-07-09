# frozen_string_literal: true

# App root: send admins to the dashboard, everyone else to the admin login.
class RootController < WebController
  def index
    if request.env["warden"]&.authenticate(scope: :admin)
      redirect_to backoffice_dashboard_path
    else
      redirect_to new_admin_session_path
    end
  end
end
