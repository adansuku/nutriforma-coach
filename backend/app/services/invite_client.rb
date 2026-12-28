# frozen_string_literal: true

# Invites a client to an organization (NUTRI-044): creates the `invited`
# CoachClient row whose code the client accepts. With an email only that
# email may accept it; without one, anyone holding the code. No email is
# sent (NUTRI-059). The coach is the inviter unless `coach_id` names another
# owner/coach member (the controller only lets the owner do that). One
# pending invitation per coach and email: re-inviting revokes the previous
# one. Only invitations the inviter could archive themselves are revoked
# (assign_plans reach): the owner's re-invite replaces any, a coach's only
# their own, so a coach can't silently cancel a colleague's invitation.
# Staff in support mode (NUTRI-075) invite with no User behind:
# `invited_by: nil`, their `inviter_role:` (the owner's) and a required
# `coach_id`. Raises ActiveRecord::RecordInvalid (→ 422) on an invalid
# email, an email of a member or of a current client, or a wrong coach.
class InviteClient
  def initialize(organization:, invited_by:, email: nil, coach_id: nil, inviter_role: nil)
    @organization = organization
    @invited_by = invited_by
    @email = email
    @coach_id = coach_id.presence
    @inviter_role = inviter_role
  end

  def call
    ActiveRecord::Base.transaction do
      @organization.lock!
      link = @organization.coach_clients.new(invited_by: @invited_by, email: @email, invited_by_staff: @invited_by.nil?)
      link.coach = coach_for(link)
      link.validate!
      check_email!(link) if link.email
      link.save!
      link
    end
  end

  private

  def coach_for(link)
    return link.reject!(:invalid_coach) if @invited_by.nil? && @coach_id.nil?
    return @invited_by if @coach_id.nil? || @coach_id == @invited_by&.id

    @organization.member_user(@coach_id, roles: Organization::COACH_ROLES) || link.reject!(:invalid_coach)
  end

  def check_email!(link)
    user = User.find_by(email: link.email)
    link.reject!(:already_member) if user && @organization.memberships.exists?(user_id: user.id)
    link.reject!(:already_client) if user && @organization.coach_clients.active.exists?(client_id: user.id)

    revoke_previous!(link)
  end

  def revoke_previous!(link)
    previous = @organization.coach_clients.pending.where(email: link.email)
    previous = previous.where(coach_id: @invited_by&.id) unless inviter_reach == :all

    now = Time.current
    previous.update_all(status: "archived", archived_at: now, updated_at: now)
  end

  def inviter_reach
    role = @inviter_role || @invited_by&.role_in(@organization)
    Organizations::PermissionMatrix.scope_for(role, :assign_plans)
  end
end
