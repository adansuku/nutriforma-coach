# frozen_string_literal: true

# Self-registration (POST /v1/auth/register), NUTRI-043. In one transaction:
# - creates the user with role `athlete` (default) or `coach`; any other role
#   fails validation (→ 422), it is never silently downgraded;
# - a coach also gets a one-person organization with them as owner
#   (`organization_name`, or an i18n default);
# - with an `invitation_token`, the new user accepts that invitation
#   (same rules as AcceptInvitation);
# - with an `invitation_code` (NUTRI-044), the new user becomes the client
#   of that coach (same rules as AcceptClientInvitation). A client account
#   is always an `athlete`: a requested `coach` role is ignored, so signing
#   up with a code never creates an organization.
# If anything fails (incl. an unknown token or code), nothing is created.
# Raises ActiveRecord::RecordInvalid; returns the persisted User.
class RegisterUser
  def initialize(params)
    @params = params.to_h.symbolize_keys
  end

  def call
    ActiveRecord::Base.transaction do
      invitation = find_invitation
      client_invitation = find_client_invitation
      user = User.create!(@params.slice(:email, :password, :name, :consented_at, :disclaimer_version,
                                        :disclaimer_accepted_at).merge(role: role_for(client_invitation)))
      CreateOrganization.new(owner: user, name: @params[:organization_name]).call if user.coach?
      AcceptInvitation.new(user: user, invitation: invitation).call if invitation
      AcceptClientInvitation.new(user: user, coach_client: client_invitation).call if client_invitation
      user
    end
  end

  private

  def role_for(client_invitation)
    requested = @params[:role].presence || "athlete"
    client_invitation && requested == "coach" ? "athlete" : requested
  end

  def find_invitation
    token = @params[:invitation_token].presence
    return unless token

    Invitation.find_by(token: token) || invalid!(Invitation.new)
  end

  def find_client_invitation
    code = @params[:invitation_code].presence
    return unless code

    CoachClient.find_by(code: code.to_s.upcase) || invalid!(CoachClient.new)
  end

  def invalid!(record)
    record.errors.add(:base, :invalid)
    raise ActiveRecord::RecordInvalid, record
  end
end
