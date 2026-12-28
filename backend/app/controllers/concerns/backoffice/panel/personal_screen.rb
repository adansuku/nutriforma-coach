# frozen_string_literal: true

module Backoffice
  module Panel
    # Screens about the signed-in member's own account. Staff in support mode
    # (NUTRI-075) have none here: any request goes back to the panel home,
    # without changing or auditing anything.
    module PersonalScreen
      extend ActiveSupport::Concern

      included do
        before_action :leave_support_mode, if: :support_mode?
      end

      private

      def leave_support_mode
        skip_authorization
        redirect_to backoffice_panel_root_path, status: :see_other
      end
    end
  end
end
