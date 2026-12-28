# frozen_string_literal: true

module Checkins
  # The coach's decision on a pending check-in review (NUTRI-061). Who may
  # call it is decided by CheckinReviewPolicy#decide?.
  #
  #   action "apply"   → the engine's proposal;
  #   action "modify"  → kcal_pct (integer -20..20) and volume_pct (integer
  #                      -60..30); blank means 0;
  #   action "discard" → no adjustment.
  # All take an optional `comment` to the client (max 1000). `decided_by` is
  # the User, nil for the staff in support mode. `today` is the request's.
  #
  # apply/modify create the check-in's Adjustment (unless there is nothing to
  # record). Then, with `engine_plans` on, the next week is regenerated; with
  # it off, the next 7 days of the coach's plans are adjusted
  # (Calendar::ApplyAdjustment).
  #
  # → Result(review:, adjustment:, operation:, effect:, counts:), effect:
  #   :regeneration      the engine regenerates the check-in's next week;
  #   :calendar_adjusted `operation` changed `counts` of the next 7 days;
  #   :nothing_to_change coach plans: nothing to change in the next 7 days;
  #   :discarded         coach plans: discarded, nothing touched.
  # Errors: DecideReview::Error (i18n message, `code`): invalid_action,
  # not_pending, link_inactive, invalid_kcal_pct, invalid_volume_pct,
  # comment_too_long.
  class DecideReview
    ACTIONS = { "apply" => "applied", "modify" => "modified", "discard" => "discarded" }.freeze
    KCAL_RANGE = (-20..20)
    VOLUME_RANGE = (-60..30)

    Result = Data.define(:review, :adjustment, :operation, :effect, :counts)

    class Error < StandardError
      attr_reader :code

      def initialize(code, **interpolations)
        @code = code.to_s
        super(I18n.t("errors.checkin_reviews.#{code}", **interpolations))
      end
    end

    def initialize(review:, action:, decided_by:, today:, kcal_pct: nil, volume_pct: nil, comment: nil)
      @review = review
      @action = action.to_s
      @decided_by = decided_by
      @today = today
      @kcal_pct = kcal_pct
      @volume_pct = volume_pct
      @comment = comment.to_s.strip.presence
    end

    def call
      validate!
      result = ActiveRecord::Base.transaction do
        # Link first, then review: the same order as check-in and unlink.
        link = @review.coach_client
        link.lock!
        @review.lock!
        raise Error, :link_inactive unless link.active?
        raise Error, :not_pending unless @review.proposed?

        decide(link)
      end
      enqueue_regeneration if result.effect == :regeneration
      result
    end

    private

    def validate!
      raise Error, :invalid_action unless ACTIONS.key?(@action)
      raise Error.new(:comment_too_long, max: CheckinReview::COMMENT_MAX_LENGTH) if too_long?
      return unless @action == "modify"

      @kcal_pct = percent!(@kcal_pct, KCAL_RANGE, :invalid_kcal_pct)
      @volume_pct = percent!(@volume_pct, VOLUME_RANGE, :invalid_volume_pct)
    end

    def too_long?
      @comment.to_s.length > CheckinReview::COMMENT_MAX_LENGTH
    end

    def percent!(value, range, code)
      number = value.to_s.strip.empty? ? 0 : Integer(value.to_s.strip, 10, exception: false)
      raise Error.new(code, min: range.min, max: range.max) unless number && range.cover?(number)

      number
    end

    def decide(link)
      adjustment = record_adjustment
      operation, counts, effect = apply_effect(link, adjustment)
      @review.update!(status: ACTIONS.fetch(@action), comment: @comment, decided_at: Time.current,
                      decided_by: @decided_by, calendar_operation: operation)
      notify_client(adjustment)
      Result.new(review: @review, adjustment: adjustment, operation: operation, effect: effect, counts: counts)
    end

    # NUTRI-029: the client learns the decision, in the same transaction.
    def notify_client(adjustment)
      payload = { status: @review.status, comment: @review.comment, delta_kcal: adjustment&.delta_kcal,
                  delta_volume: adjustment&.delta_volume }
      client = @review.checkin.user
      Notify.call(user: client, kind: "checkin_reviewed", payload: payload, dedupe_key: "checkin_reviewed:#{@review.id}")
      notify_comment(client)
    end

    # NUTRI-059: a comment of the coach is also its own notice (email by default).
    def notify_comment(client)
      return unless @review.comment

      coach = @review.coach_client.coach
      Notify.call(user: client, kind: "coach_comment", dedupe_key: "coach_comment:#{@review.id}",
                  payload: { comment: @review.comment, coach_id: coach.id, coach_name: coach.name.presence || coach.email,
                             checkin_id: @review.checkin_id })
    end

    def record_adjustment
      values = adjustment_values
      return unless values

      @review.checkin.create_adjustment!(date: @review.checkin.date || @today, **values)
    end

    def adjustment_values
      case @action
      when "apply"
        @review.slice(:delta_kcal, :delta_volume, :notes, :rule).symbolize_keys if @review.proposal?
      when "modify"
        return unless @review.proposal? || @kcal_pct != 0 || @volume_pct != 0

        { delta_kcal: @kcal_pct, delta_volume: @volume_pct / 100.0, rule: @review.rule,
          notes: I18n.t("checkin_reviews.modified_note") }
      end
    end

    def apply_effect(link, adjustment)
      return [ nil, {}, :regeneration ] if link.engine_plans
      return [ nil, {}, :discarded ] if @action == "discard"
      return [ nil, {}, :nothing_to_change ] unless adjustment

      result = Calendar::ApplyAdjustment.new(organization: link.organization, coach_client: link,
                                             performed_by: @decided_by, today: @today,
                                             kcal_pct: adjustment.delta_kcal, volume_delta: adjustment.delta_volume).call
      [ result.operation, result.report[:counts], result.operation ? :calendar_adjusted : :nothing_to_change ]
    end

    def enqueue_regeneration
      RegenerateWeeklyPlansJob.perform_later(@review.checkin.user_id, checkin_id: @review.checkin_id)
    end
  end
end
