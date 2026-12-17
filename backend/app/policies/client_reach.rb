# frozen_string_literal: true

# Whether the current user reaches a coach link (CoachClient) for a cell of
# Organizations::PermissionMatrix (NUTRI-044/048): :all → every client of the
# organization, :own → the coach's own clients, :assigned → the clients the
# user assists. Included by policies whose record is a CoachClient.
module ClientReach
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
