# frozen_string_literal: true

module Backoffice
  module Panel
    # The coach's own notices in the panel (NUTRI-059):
    #   GET  /admin/panel/notices           latest notices, unread first marked
    #   POST /admin/panel/notices/read_all  mark them all as read
    # The unread count of the nav comes from the same table. Staff in support
    # mode have no notices of their own: they go back to the panel's home.
    class NoticesController < BaseController
      def index
        return leave_support_mode_page if support_mode?

        authorize current_coach, :index?, policy_class: NoticePolicy
        @notices = policy_scope(Notice).for_coach.latest.limit(Notice::LIST_LIMIT).to_a
        @unread_count = policy_scope(Notice).for_coach.unread.count
        @linkable_clients = linkable_clients(@notices)
        @plan_exports = plan_exports(@notices)
      end

      def read_all
        return leave_support_mode_page if support_mode?

        authorize current_coach, :read_all?, policy_class: NoticePolicy
        policy_scope(Notice).for_coach.unread.update_all(read_at: Time.current, updated_at: Time.current)
        redirect_to backoffice_panel_notices_path, status: :see_other, notice: t("backoffice.panel.notices.all_read")
      end

      private

      def leave_support_mode_page
        skip_authorization
        redirect_to backoffice_panel_root_path
      end

      # Links of the payloads the coach can still open (same organization,
      # inside their reach); the rest show as plain text.
      def linkable_clients(notices)
        ids = notices.filter_map { |notice| notice.payload["coach_client_id"] }.uniq
        policy_scope(current_organization.coach_clients).where(id: ids).pluck(:id).to_set
      end

      # Exports of the payloads that the sweep has not deleted yet (NUTRI-039);
      # a notice about a deleted one goes to the client's file.
      def plan_exports(notices)
        ids = notices.filter_map { |notice| notice.payload["plan_export_id"] }
        ids.empty? ? Set.new : PlanExport.where(id: ids, coach_client_id: @linkable_clients).pluck(:id).to_set
      end
    end
  end
end
