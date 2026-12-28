# frozen_string_literal: true

# Owner actions on a member (NUTRI-043): change their role or remove them.
# An organization always keeps at least one owner, so demoting or removing
# the last owner raises ActiveRecord::RecordInvalid (→ 422). The
# organization row is locked so two concurrent requests can't each remove
# "the other" owner.
class ManageMembership
  def initialize(membership)
    @membership = membership
  end

  def change_role!(role)
    ActiveRecord::Base.transaction do
      lock_and_reload!
      guard_last_owner! unless role == "owner"
      @membership.update!(role: role)
      @membership
    end
  end

  def remove!
    ActiveRecord::Base.transaction do
      lock_and_reload!
      guard_last_owner!
      drop_client_assignments!
      @membership.destroy!
    end
  end

  private

  # Lock the organization, then re-read the member so the last-owner guard
  # sees the role committed by any request that held the lock before us.
  def lock_and_reload!
    @membership.organization.lock!
    @membership.reload
  end

  # A removed assistant must not keep (or regain on re-joining) the clients
  # they were assigned to (NUTRI-044).
  def drop_client_assignments!
    CoachClientAssistant.where(assistant_id: @membership.user_id)
                        .where(coach_client_id: @membership.organization.coach_clients.select(:id))
                        .delete_all
  end

  def guard_last_owner!
    return unless @membership.last_owner?

    @membership.errors.add(:base, :last_owner)
    raise ActiveRecord::RecordInvalid, @membership
  end
end
