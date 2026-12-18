# frozen_string_literal: true

module V1
  # The conversation of a client of an organization, as the coach side sees it
  # (NUTRI-060), per ConversationPolicy: assistants read, only the owner and
  # the client's coach write.
  # GET /v1/organizations/:organization_id/clients/:client_id/conversation
  # GET|POST …/conversation/messages · PUT …/conversation/read
  class OrganizationClientConversationsController < BaseController
    include ConversationEndpoints

    after_action :verify_authorized

    private

    # Out of the user's reach (another coach's client, another organization,
    # an invitation without client yet) is 404, before any authorization.
    def link
      @link ||= begin
        organization = current_user.organizations.find(params[:organization_id])
        policy_scope(organization.coach_clients)
          .where(status: %w[active archived]).find(params[:client_id])
      end
    end
  end
end
