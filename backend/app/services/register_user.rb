# frozen_string_literal: true

# Self-registration (POST /v1/auth/register), NUTRI-043. In one transaction:
# - creates the user with role `athlete` (default) or `coach`; any other role
#   fails validation (→ 422), it is never silently downgraded;
# - a coach also gets a one-person organization with them as owner
#   (`organization_name`, or an i18n default);
# - with an `invitation_token`, the new user accepts that invitation
#   (same rules as AcceptInvitation). If anything fails, nothing is created.
# Raises ActiveRecord::RecordInvalid; returns the persisted User.
class RegisterUser
  def initialize(params)
    @params = params.to_h.symbolize_keys
  end

  def call
    ActiveRecord::Base.transaction do
      invitation = find_invitation
      user = User.create!(@params.slice(:email, :password, :name).merge(role: @params[:role].presence || "athlete"))
      CreateOrganization.new(owner: user, name: @params[:organization_name]).call if user.coach?
      AcceptInvitation.new(user: user, invitation: invitation).call if invitation
      user
    end
  end

  private

  def find_invitation
    token = @params[:invitation_token].presence
    return unless token

    Invitation.find_by(token: token) || invalid_invitation!
  end

  def invalid_invitation!
    invitation = Invitation.new
    invitation.errors.add(:base, :invalid)
    raise ActiveRecord::RecordInvalid, invitation
  end
end
