# frozen_string_literal: true

module V1
  # In-app notices of the athlete (NUTRI-029). Only athlete kinds: a coach's own
  # notices (NUTRI-059) live in the /admin panel.
  # GET /v1/notices · PUT /v1/notices/:id/read · PUT /v1/notices/read_all
  class NoticesController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: NoticePolicy
      Notices::EnsureCheckinPending.new(current_user).call
      scope = policy_scope(Notice).for_athlete
      render json: { unread_count: scope.unread.count,
                     notices: scope.latest.limit(Notice::LIST_LIMIT).map { |n| NoticeSerializer.call(n) } },
             status: :ok
    end

    def read
      notice = policy_scope(Notice).find(params[:id])
      authorize notice, :read?
      notice.mark_read!
      render json: NoticeSerializer.call(notice), status: :ok
    end

    def read_all
      authorize current_user, :read_all?, policy_class: NoticePolicy
      policy_scope(Notice).for_athlete.unread.update_all(read_at: Time.current, updated_at: Time.current)
      render json: { unread_count: 0 }, status: :ok
    end
  end
end
