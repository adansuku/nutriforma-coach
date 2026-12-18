# frozen_string_literal: true

# AI generation of library items (NUTRI-055). The `generate_ai` cell of
# Organizations::PermissionMatrix decides who generates and sees the
# organization's generations (owner and coach :all, assistant :draft — the
# items are always drafts —, athlete never); staff in support mode act as
# owner (SupportActor). `record` is the Organization for index/create and the
# AiGeneration for show; controllers scope first (Scope), so another
# organization's generation is 404 before reaching show?. Publishing the
# drafts stays with LibraryItemPolicy.
class AiGenerationPolicy < OrganizationScopedPolicy
  def index?
    can?(:generate_ai)
  end

  def create?
    can?(:generate_ai)
  end

  def show?
    can?(:generate_ai) && record.organization_id.present? && record.organization_id == organization.id
  end

  # The generations of the organizations where the actor may generate.
  class Scope < Scope
    def resolve
      ids = user.organization_roles.filter_map do |organization_id, role|
        organization_id if Organizations::PermissionMatrix.allowed?(role, :generate_ai)
      end
      scope.where(organization_id: ids)
    end
  end
end
