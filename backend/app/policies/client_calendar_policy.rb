# frozen_string_literal: true

# A client's calendar (NUTRI-048). The record is the CoachClient link, already
# looked up through CoachClientPolicy::Scope (out of reach → 404); this only
# decides what the user may do with it (→ 403):
#   show? → view_clients (owner all, coach own, assistant assigned)
#   edit? → assign_plans (owner all, coach own; an assistant never writes)
class ClientCalendarPolicy < OrganizationScopedPolicy
  include ClientReach

  def show?
    in_reach?(:view_clients)
  end

  def edit?
    in_reach?(:assign_plans)
  end
end
