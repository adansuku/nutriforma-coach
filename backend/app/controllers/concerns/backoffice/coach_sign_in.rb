# frozen_string_literal: true

module Backoffice
  # Signs an organization member in to the web backoffice (Warden scope
  # :coach, cookie session, never a JWT). Shared by the login (NUTRI-073) and
  # the public sign-up and invitation pages (NUTRI-100); the page that sets a
  # member's new password (NUTRI-103) only closes the session.
  module CoachSignIn
    extend ActiveSupport::Concern
    include Backoffice::SupportSession

    private

    # The whole session is renewed against fixation. Remember-me is ignored for
    # coach accounts: session cookie only (provisional).
    def start_coach_session(user)
      close_web_session
      warden.set_user(user, scope: :coach, event: :authentication)
    end

    # Signs out whoever uses this browser, coach or staff: the support mode is
    # closed (recording the exit) and the session starts from scratch.
    def close_web_session
      end_support_session(current_admin) # Also loads the admin, so logout forgets it.
      warden.logout(:admin)
      warden.logout(:coach)
      reset_session
    end
  end
end
