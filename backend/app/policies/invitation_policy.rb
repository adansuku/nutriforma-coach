# frozen_string_literal: true

# Member invitations of an organization: manage_members (owner only) in the
# permission matrix. The public preview and the acceptance are keyed by the
# token itself (the secret); the business rules of accepting (email match,
# expiry, already member) live in AcceptInvitation.
class InvitationPolicy < OrganizationScopedPolicy
  def index?
    can?(:manage_members)
  end

  def create?
    can?(:manage_members)
  end

  def destroy?
    can?(:manage_members)
  end

  def preview?
    true
  end

  def accept?
    user.present?
  end
end
