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
      @membership.organization.lock!
      guard_last_owner! unless role == "owner"
      @membership.update!(role: role)
      @membership
    end
  end

  def remove!
    ActiveRecord::Base.transaction do
      @membership.organization.lock!
      guard_last_owner!
      @membership.destroy!
    end
  end

  private

  def guard_last_owner!
    return unless @membership.last_owner?

    @membership.errors.add(:base, :last_owner)
    raise ActiveRecord::RecordInvalid, @membership
  end
end
