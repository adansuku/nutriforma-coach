# frozen_string_literal: true

module Backoffice
  # Signs an organization member in to the web backoffice (Warden scope
  # :coach, cookie session, never a JWT). Shared by the login (NUTRI-073) and
  # the public sign-up and invitation pages (NUTRI-100).
  module CoachSignIn
    extend ActiveSupport::Concern
    include Backoffice::SupportSession

    private

    # A staff session never survives: its support mode is closed (recording
    # the exit) and it is signed out. The whole session is renewed against
    # fixation. Remember-me is ignored for coach accounts: session cookie
    # only (provisional).
    def start_coach_session(user)
      end_support_session(current_admin) # Also loads the admin, so logout forgets it.
      warden.logout(:admin)
      reset_session
      warden.set_user(user, scope: :coach, event: :authentication)
    end
  end
end
