# frozen_string_literal: true

module Backoffice
  module Panel
    # The coach's check-in inbox and review (NUTRI-061), over
    # CheckinInboxQuery and Checkins::DecideReview:
    #   GET   /admin/panel/checkins      pending first, then recently decided
    #   GET   /admin/panel/checkins/:id  values, trends, proposal and decision
    #   PATCH /admin/panel/checkins/:id  decision=apply|modify|discard
    # Scope first: a review out of reach, of another organization or of an
    # unlinked client is 404; an assistant reads but deciding is 403.
    class CheckinsController < BaseController
      TREND_CHECKINS = 6
      FORM_FIELDS = %i[decision kcal_pct volume_pct comment].freeze

      def index
        authorize current_organization, :index?, policy_class: CheckinReviewPolicy
        query = CheckinInboxQuery.new(coach_links: policy_scope(current_organization.coach_clients))
        @pending = query.pending.to_a
        @recent = query.recent.to_a
      end

      def show
        authorize review, :show?
        load_review
      end

      def update
        authorize review, :decide?
        audit_resource(review)
        result = decide
        redirect_to backoffice_panel_checkin_path(review), status: :see_other,
                                                           notice: helpers.panel_decision_notice(result)
      rescue Checkins::DecideReview::Error => e
        @error = e.message
        @error_code = e.code
        review.reload
        load_review
        render :show, status: :unprocessable_content
      end

      private

      def review
        @review ||= policy_scope(CheckinReview, policy_scope_class: CheckinReviewPolicy::Scope)
                    .where(coach_client_id: CoachClient.where(organization: current_organization).select(:id))
                    .includes(:decided_by, :calendar_operation, coach_client: :client, checkin: :adjustment)
                    .find(params[:id])
      end

      def decide
        Checkins::DecideReview.new(review: review, action: form_values[:decision], decided_by: panel_author,
                                   today: Time.zone.today, **form_values.slice(:kcal_pct, :volume_pct, :comment)).call
      end

      # What was submitted, also to fill the form again after an error. A
      # non-text value (malformed form) counts as blank.
      def form_values
        @form_values ||= FORM_FIELDS.index_with { |name| params[name] if params[name].is_a?(String) }
      end

      def load_review
        @link = review.coach_client
        @checkin = review.checkin
        @values = form_values
        client = @link.client
        @history = client.checkins.order(week: :desc, created_at: :desc).limit(TREND_CHECKINS).to_a
        today = Time.zone.today
        @weight = ProgressQuery.new(client).call(from: today - ClientOverviewQuery::PROGRESS_WEEKS.weeks, to: today)[:weight]
        @engine_week = today + 1..today + Calendar::ApplyAdjustment::DAYS
      end
    end
  end
end
