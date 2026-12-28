# frozen_string_literal: true

module V1
  # Weekly check-ins. POST runs the rules engine to produce an adjustment.
  # GET /v1/checkins · GET /v1/checkins/prepare · POST /v1/checkins
  class CheckinsController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: CheckinPolicy
      checkins = current_user.checkins.includes(:adjustment, review: :coach_client).order(week: :desc)
      render json: checkins.map { |c| CheckinSerializer.call(c).merge(review: CheckinReviewSerializer.call(c.review)) },
             status: :ok
    end

    # Pre-filled check-in to reduce friction (weight from last measurement,
    # workouts_done from marked sessions).
    def prepare
      authorize current_user, :index?, policy_class: CheckinPolicy
      # The plan the athlete is living, not the highest week: a coach may lay
      # weeks ahead (NUTRI-048).
      last_plan = current_user.training_plans.current_first(Time.zone.today).first
      render json: {
        week: (current_user.checkins.maximum(:week) || 0) + 1,
        weight: current_user.measurements.order(:date).last&.weight,
        workouts_done: Completion.workout_days(last_plan),
        workouts_planned: last_plan&.sessions&.count || 0
      }, status: :ok
    end

    def create
      authorize current_user, :create?, policy_class: CheckinPolicy
      checkin, adjustment, review = ProcessCheckin.new(current_user, checkin_params).call
      render json: {
        checkin: CheckinSerializer.call(checkin),
        adjustment: AdjustmentSerializer.call(adjustment),
        review: CheckinReviewSerializer.call(review)
      }, status: :created
    end

    private

    def checkin_params
      params.require(:checkin).permit(
        :week, :date, :weight, :energy, :hunger, :sleep, :adherence, :workouts_done,
        :digest_bloating, :digest_transit, :rpe, :performance, :discomfort, extras: {}
      )
    end
  end
end
