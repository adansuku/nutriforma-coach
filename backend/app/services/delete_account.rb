# frozen_string_literal: true

# GDPR account erasure (NUTRI-034). Requires the current password. Refused
# while the user is the last owner of an organization (they must hand it
# over first). Hard-deletes the user in one transaction; every dependent row
# goes with them through the `dependent:` options and FK actions (checked by
# spec/services/delete_account_spec.rb against every FK to users). Copies of
# the user's name or email kept in other people's rows are erased too.
class DeleteAccount
  class Refused < StandardError; end

  def initialize(user:, password:)
    @user = user
    @password = password.to_s
  end

  # Raises Refused (message already localised) or returns true.
  def call
    raise Refused, I18n.t("users.errors.wrong_password") unless @user.valid_password?(@password)

    ActiveRecord::Base.transaction do
      lock_organizations
      raise Refused, I18n.t("users.errors.last_owner") if last_owner?

      erase_copies
      @user.destroy!
    end
    true
  end

  private

  # No FK reaches these: the invitation the user accepted holds their email,
  # and the notices their coaches got hold their name (Notify::ToCoach).
  def erase_copies
    Invitation.where(accepted_by_id: @user.id).delete_all
    Notice.where("payload ->> 'client_id' = ?", @user.id).delete_all
  end

  # As ManageMembership: two owners leaving at once can't each count on the
  # other one staying. Ordered, so they can't deadlock either.
  def lock_organizations
    Organization.where(id: @user.memberships.select(:organization_id)).order(:id).lock.load
  end

  def last_owner?
    @user.memberships.includes(:organization).any?(&:last_owner?)
  end
end
