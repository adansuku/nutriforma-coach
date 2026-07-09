# frozen_string_literal: true

Avo.configure do |config|
  # Admin panel mounted at /admin (see config/routes.rb).
  config.root_path = "/admin"

  # The signed-in staff account is an Admin (session-based devise).
  config.current_user_method = :current_admin

  # Sign-out returns to the admin login.
  config.sign_out_path_name = :destroy_admin_session_path
end
