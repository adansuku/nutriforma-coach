# frozen_string_literal: true

# A user accepts a client invitation by its code (NUTRI-044) and becomes the
# client of that coach. Raises ActiveRecord::RecordInvalid (→ 422) when the
# code is no longer `invited` or has expired, when it was sent to another
# email, when the user is a member of that organization, when they already
# have an active coach, or when the inviting coach is no longer an owner or
# coach of the organization (removed or demoted after inviting).
class AcceptClientInvitation
  def initialize(user:, coach_client:)
    @user = user
    @link = coach_client
  end

  # Returns the now active CoachClient.
  def call
    ActiveRecord::Base.transaction do
      @link.lock!
      check!
      @link.update!(client: @user, status: "active", accepted_at: Time.current)
      notify_coach
      @link
    rescue ActiveRecord::RecordNotUnique
      # A concurrent acceptance gave the user an active coach first.
      @link.reject!(:already_coached)
    end
  end

  private

  # NUTRI-059: the coach learns their invitation was accepted.
  def notify_coach
    Notify.call(user: @link.coach, kind: "invitation_accepted", dedupe_key: "invitation_accepted:#{@link.id}",
                payload: { coach_client_id: @link.id, client_id: @user.id, client_name: @user.name.presence || @user.email })
  end

  def coach_still_in_organization?
    @link.organization.memberships.exists?(user_id: @link.coach_id, role: Organization::COACH_ROLES)
  end

  def check!
    @link.reject!(:not_invited) unless @link.invited?
    @link.reject!(:expired) if @link.expired?
    @link.reject!(:email_mismatch) if @link.email && !@link.email.casecmp?(@user.email)
    @link.reject!(:coach_unavailable) unless coach_still_in_organization?
    @link.reject!(:member_of_organization) if @link.organization.memberships.exists?(user_id: @user.id)
    @link.reject!(:already_coached) if @user.coach_links.active.exists?
  end
end
