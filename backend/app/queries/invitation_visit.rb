# frozen_string_literal: true

# What a visitor of a member invitation page can do (NUTRI-100). `viewer` is
# the User signed in to the web backoffice, nil when anonymous.
# State: :unknown, :expired, :revoked, :accepted (link unusable),
# :another_email, :already_member, :active_client (explained, nothing to do),
# :accept (signed in), :sign_in (has an account) or :register.
class InvitationVisit
  attr_reader :invitation, :viewer

  def initialize(invitation:, viewer:)
    @invitation = invitation
    @viewer = viewer
  end

  def state
    return :unknown unless invitation
    return invitation.status.to_sym unless invitation.pending?
    return :another_email if viewer && !invitation.email.casecmp?(viewer.email)
    return :already_member if member?(invitee)
    return :active_client if active_client?
    return :accept if viewer

    invitee ? :sign_in : :register
  end

  # The account of the invited email, if there is one.
  def invitee
    @invitee ||= viewer_is_invitee? ? viewer : User.find_for_authentication(email: invitation.email)
  end

  # Accepting turns an athlete account into a coach one, and the app stops
  # showing that account its own plan: the page warns before that.
  def turns_athlete_into_coach?
    %i[accept sign_in].include?(state) && !invitee.coach?
  end

  # An existing account without a recorded acceptance of the privacy policy has
  # to give it to accept the invitation (NUTRI-103).
  def asks_for_consent?
    %i[accept sign_in].include?(state) && invitee.consented_at.nil?
  end

  def viewer_member?
    !invitation.nil? && member?(viewer)
  end

  private

  def viewer_is_invitee?
    !viewer.nil? && invitation.email.casecmp?(viewer.email)
  end

  def member?(user)
    !user.nil? && invitation.organization.memberships.exists?(user_id: user.id)
  end

  def active_client?
    !invitee.nil? && invitation.organization.coach_clients.active.exists?(client_id: invitee.id)
  end
end
