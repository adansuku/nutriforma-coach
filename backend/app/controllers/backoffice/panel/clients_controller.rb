# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's clients: GET /admin/panel/clients. Placeholder until
    # the clients screens land (NUTRI-073, task 5).
    class ClientsController < BaseController
      def index
        authorize current_organization, :index?, policy_class: CoachClientPolicy
      end
    end
  end
end
