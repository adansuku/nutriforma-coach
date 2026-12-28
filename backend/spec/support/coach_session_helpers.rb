# frozen_string_literal: true

# Signs an organization member in to the coach panel (/admin/panel) the way
# a browser does (NUTRI-073): the shared /admin login form, which stores the
# user in the Warden scope :coach. Not a Devise mapping, so Devise's
# `sign_in user, scope: ...` test helper cannot be used for it.
module CoachSessionHelpers
  def sign_in_coach(user, password: "password123")
    post "/admin/sign_in", params: { admin: { email: user.email, password: password } }
    raise "coach sign-in failed for #{user.email} (#{response.status})" unless response.location&.end_with?("/admin/panel")
  end
end

RSpec.configure do |config|
  config.include CoachSessionHelpers, type: :request
end
