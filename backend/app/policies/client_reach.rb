# frozen_string_literal: true

# Whether the current user reaches a coach link (CoachClient) for a cell of
# Organizations::PermissionMatrix (NUTRI-044/048): :all → every client of the
# organization, :own → the coach's own clients, :assigned → the clients the
# user assists, :read_only (NUTRI-050, assistant on view_client_data) → the
# same clients as :assigned: the cell only says the user never writes, and
# read checks are the only ones that use it. Included by policies whose
# record is a CoachClient (or that override `reach_link`).
module ClientReach
  private

  def in_reach?(action)
    case Organizations::PermissionMatrix.scope_for(member_role, action)
    when :all then true
    when :own then reach_link.coach_id == user.id
    when :assigned, :read_only then reach_link.coach_client_assistants.exists?(assistant_id: user.id)
    else false
    end
  end

  def reach_link
    record
  end
end
