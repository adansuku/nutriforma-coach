# frozen_string_literal: true

module V1
  # The conversation of the authenticated client with their coach (NUTRI-060).
  # GET /v1/conversation · GET|POST /v1/conversation/messages · PUT /v1/conversation/read
  # A client without an active coach link gets 404.
  class ConversationsController < BaseController
    include ConversationEndpoints

    after_action :verify_authorized

    private

    def link
      @link ||= current_user.active_coach_link or raise ActiveRecord::RecordNotFound
    end
  end
end
