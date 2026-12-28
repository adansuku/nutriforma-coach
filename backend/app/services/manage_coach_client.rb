# frozen_string_literal: true

# Changes to an existing coach <-> client link (NUTRI-044). Who may call
# each method is decided by CoachClientPolicy; this enforces the business
# rules and raises ActiveRecord::RecordInvalid (→ 422) when one is broken.
# Every change locks the row so concurrent requests apply one after another.
class ManageCoachClient
  def initialize(coach_client)
    @link = coach_client
  end

  # PATCH: `coach_id` (reassign to another owner/coach member) and/or
  # `engine_plans` (cast as a boolean attribute), applied together or not at
  # all. nil keeps the current value.
  def update!(coach_id: nil, engine_plans: nil)
    with_lock do
      ensure_not_archived!
      @link.coach = new_coach(coach_id) unless coach_id.nil?
      @link.engine_plans = engine_plans unless engine_plans.nil?
      @link.save!
    end
  end

  # An `invited` row is revoked (its code stops working); an `active` one
  # ends the relationship (also used when the client unlinks). NUTRI-061:
  # pending check-in reviews are discarded and, being a solo athlete again,
  # the client gets their next week generated.
  def archive!
    released = 0
    with_lock do
      ensure_not_archived!
      @link.update!(status: "archived", archived_at: Time.current)
      released = discard_pending_reviews
    end
    RegenerateWeeklyPlansJob.perform_later(@link.client_id) if released.positive? && @link.client_id
    @link
  end

  # Idempotent: assigning an already assigned assistant changes nothing.
  def add_assistant!(user_id)
    with_lock do
      ensure_not_archived!
      assistant = @link.organization.member_user(user_id, roles: %w[assistant]) || @link.reject!(:invalid_assistant)
      @link.coach_client_assistants.find_or_create_by!(assistant: assistant)
    end
  end

  # Idempotent: removing an assistant that isn't assigned changes nothing.
  def remove_assistant!(user_id)
    with_lock { @link.coach_client_assistants.where(assistant_id: user_id.to_s).destroy_all }
  end

  private

  def discard_pending_reviews
    now = Time.current
    CheckinReview.proposed.where(coach_client_id: @link.id)
                 .update_all(status: "discarded", decided_at: now, updated_at: now)
  end

  def with_lock
    ActiveRecord::Base.transaction do
      @link.lock!
      yield
    end
    @link.reload
  end

  def ensure_not_archived!
    @link.reject!(:archived) if @link.archived?
  end

  def new_coach(coach_id)
    @link.organization.member_user(coach_id, roles: Organization::COACH_ROLES) || @link.reject!(:invalid_coach)
  end
end
