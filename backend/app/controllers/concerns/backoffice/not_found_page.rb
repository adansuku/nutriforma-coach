# frozen_string_literal: true

module Backoffice
  # The backoffice's own 404 (NUTRI-102): a record that doesn't exist or is out
  # of reach, or an unknown URL. Rendered inside the shell of the area, always
  # as HTML, with no trace of the lookup.
  module NotFoundPage
    extend ActiveSupport::Concern

    included do
      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    end

    private

    def render_not_found
      render "backoffice/shared/not_found", status: :not_found, formats: :html, content_type: "text/html"
    end
  end
end
