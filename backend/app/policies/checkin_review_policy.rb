# frozen_string_literal: true

# A coach's review of a client's check-in (NUTRI-061), with the reach of its
# coach link:
#   index?  → view_client_data (`record` is the Organization)
#   show?   → view_client_data (owner all, coach own, assistant assigned)
#   decide? → assign_plans (owner all, coach own; an assistant never writes)
# Controllers scope first (Scope → 404 out of reach), then authorize (→ 403).
# Only reviews of active links are reachable.
class CheckinReviewPolicy < OrganizationScopedPolicy
  include ClientReach

  def index?
    can?(:view_client_data)
  end

  def show?
    record.coach_client.active? && in_reach?(:view_client_data)
  end

  def decide?
    record.coach_client.active? && in_reach?(:assign_plans)
  end

  private

  def organization
    record.is_a?(Organization) ? record : record.coach_client.organization
  end

  # ClientReach reads the coach link.
  def reach_link
    record.coach_client
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      scope.where(coach_client_id: links.select(:id))
    end

    private

    def links
      by_reach = user.organization_roles
                     .group_by { |_org, role| Organizations::PermissionMatrix.scope_for(role, :view_client_data) }
                     .transform_values { |pairs| pairs.map(&:first) }
      active = CoachClient.active

      active.where(organization_id: by_reach.fetch(:all, []))
            .or(active.where(organization_id: by_reach.fetch(:own, []), coach_id: user.id))
            .or(active.where(organization_id: by_reach.fetch(:read_only, []), id: assigned_ids))
    end

    def assigned_ids
      CoachClientAssistant.where(assistant_id: user.id).select(:coach_client_id)
    end
  end
end
