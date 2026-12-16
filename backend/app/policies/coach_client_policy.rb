# frozen_string_literal: true

# Clients of an organization (NUTRI-044). Every rule is a cell of
# Organizations::PermissionMatrix applied to the client's reach:
#   view_clients     → see (owner all, coach own, assistant assigned)
#   invite_clients   → invite
#   assign_plans     → engine_plans, archive, assistants (owner all, coach own)
#   reassign_clients → change the coach, or invite on behalf of another coach
# Controllers scope first (Scope below → 404 for a client out of reach), then
# authorize (→ 403). The code preview/acceptance are keyed by the code itself.
class CoachClientPolicy < OrganizationScopedPolicy
  # `record` is the Organization for index/create.
  def index?
    can?(:view_clients)
  end

  def create?
    can?(:invite_clients)
  end

  def invite_for_another_coach?
    can?(:reassign_clients)
  end

  def show?
    in_reach?(:view_clients)
  end

  def update?
    in_reach?(:assign_plans)
  end

  alias archive? update?
  alias manage_assistants? update?

  def reassign?
    in_reach?(:reassign_clients)
  end

  def preview?
    true
  end

  def accept?
    user.present?
  end

  # The client side: only the client of the link may unlink it.
  def unlink?
    user.present? && record.client_id == user.id
  end

  # Clients the user can see, across every organization they belong to.
  class Scope < ApplicationPolicy::Scope
    def resolve
      by_reach = user.memberships.pluck(:organization_id, :role)
                     .group_by { |_org, role| Organizations::PermissionMatrix.scope_for(role, :view_clients) }
                     .transform_values { |pairs| pairs.map(&:first) }

      scope.where(organization_id: by_reach.fetch(:all, []))
           .or(scope.where(organization_id: by_reach.fetch(:own, []), coach_id: user.id))
           .or(scope.where(organization_id: by_reach.fetch(:assigned, []), id: assigned_ids))
    end

    private

    def assigned_ids
      CoachClientAssistant.where(assistant_id: user.id).select(:coach_client_id)
    end
  end

  private

  def in_reach?(action)
    case Organizations::PermissionMatrix.scope_for(member_role, action)
    when :all then true
    when :own then record.coach_id == user.id
    when :assigned then record.coach_client_assistants.exists?(assistant_id: user.id)
    else false
    end
  end
end
