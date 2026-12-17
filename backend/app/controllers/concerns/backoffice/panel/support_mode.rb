# frozen_string_literal: true

module Backoffice
  module Panel
    # Staff support mode inside the coach panel (NUTRI-075). With an Admin
    # signed in and an organization stored by SupportSessionsController, the
    # panel acts on that organization as a SupportActor (its owner's rights,
    # nothing anywhere else). A coach's session never uses it.
    #
    #   panel_actor  - who policies and queries ask about: the coach or the
    #                  SupportActor;
    #   panel_author - who is written as the author (created_by, invited_by,
    #                  favorites): the coach, or nil in support mode (the
    #                  SupportEvent keeps the admin).
    #
    # Every successful write (non-GET, status < 400) in support mode leaves a
    # SupportEvent: actions named create/duplicate are `create`,
    # destroy/unfavorite are `destroy`, anything else `update`. Controllers
    # name the record with `audit_resource` (always for a new record);
    # otherwise the event points to `params[:id]`. A write refused without
    # an error status calls `skip_support_audit!`.
    module SupportMode
      extend ActiveSupport::Concern
      include Backoffice::SupportSession

      CREATE_ACTIONS = %w[create duplicate].freeze
      DESTROY_ACTIONS = %w[destroy unfavorite].freeze

      included do
        after_action :audit_support_write
        helper_method :support_mode?, :support_organization, :panel_actor, :panel_author, :current_role,
                      :current_admin
      end

      private

      def current_admin
        @current_admin ||= warden.authenticate(scope: :admin)
      end

      def support_mode?
        current_coach.nil? && support_organization.present?
      end

      # The organization an Admin opened in support mode, nil otherwise.
      def support_organization
        return @support_organization if defined?(@support_organization)

        id = support_organization_id
        @support_organization = id.present? && current_admin ? Organization.find_by(id: id) : nil
      end

      # The key points to an organization deleted since: support mode ends.
      def support_organization_gone?
        current_coach.nil? && current_admin.present? && support_organization_id.present? && support_organization.nil?
      end

      def leave_gone_support_organization
        session.delete(KEY)
        redirect_to backoffice_dashboard_path, alert: I18n.t("backoffice.support.organization_gone")
      end

      def panel_actor
        @panel_actor ||= support_mode? ? SupportActor.new(admin: current_admin, organization: support_organization) : current_coach
      end

      def panel_author
        support_mode? ? nil : current_coach
      end

      def audit_resource(record, action: nil)
        @support_resource = record
        @support_action = action&.to_s
      end

      # A write that changed nothing although it answers < 400 (a delete
      # refused because the item is in use): no event.
      def skip_support_audit!
        @support_audit_skipped = true
      end

      def audit_support_write
        return if @support_audit_skipped
        return unless support_mode? && !request.get? && !request.head? && response.status < 400

        record_support_event(support_event_action, admin: current_admin, organization_id: support_organization.id,
                                                   **support_event_resource, detail: "#{controller_name}##{action_name}")
      end

      def support_event_action
        return @support_action if @support_action
        return "create" if CREATE_ACTIONS.include?(action_name)
        return "destroy" if DESTROY_ACTIONS.include?(action_name)

        "update"
      end

      def support_event_resource
        return { resource_type: @support_resource.class.name, resource_id: @support_resource.id } if @support_resource
        return {} if params[:id].blank?

        { resource_type: controller_name.classify, resource_id: params[:id] }
      end
    end
  end
end
