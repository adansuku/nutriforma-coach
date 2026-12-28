# frozen_string_literal: true

# A coach <-> client conversation (NUTRI-060), with the reach of its coach link:
#   index?  → view_client_data (`record` is the Organization; the inbox)
#   show?   → read: the client of the link, or view_client_data reach (owner all,
#             coach own, assistant assigned), also once the link is archived
#   write?  → send messages: the client of an active link, or assign_plans reach
#             (owner, own coach); an assistant never writes
#   read?   → mark as read; same as write?
# Controllers scope first (→ 404 out of reach), then authorize (→ 403).
class ConversationPolicy < OrganizationScopedPolicy
  include ClientReach

  def index?
    can?(:view_client_data)
  end

  def show?
    client_side? || in_reach?(:view_client_data)
  end

  def write?
    record.coach_client.active? && (client_side? || in_reach?(:assign_plans))
  end
  alias_method :read?, :write?

  private

  def organization
    record.is_a?(Organization) ? record : record.coach_client.organization
  end

  def reach_link
    record.coach_client
  end

  def client_side?
    record.coach_client.client_id == user.id
  end

  # Conversations of the links the user reaches (active or archived: the
  # history stays readable).
  class Scope < ApplicationPolicy::Scope
    def resolve
      scope.where(coach_client_id: links.select(:id))
    end

    private

    def links
      by_reach = user.organization_roles
                     .group_by { |_org, role| Organizations::PermissionMatrix.scope_for(role, :view_client_data) }
                     .transform_values { |pairs| pairs.map(&:first) }
      visible = CoachClient.where(status: %w[active archived])

      visible.where(organization_id: by_reach.fetch(:all, []))
             .or(visible.where(organization_id: by_reach.fetch(:own, []), coach_id: user.id))
             .or(visible.where(organization_id: by_reach.fetch(:read_only, []), id: assigned_ids))
    end

    def assigned_ids
      CoachClientAssistant.where(assistant_id: user.id).select(:coach_client_id)
    end
  end
end
