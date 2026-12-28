# frozen_string_literal: true

module Backoffice
  module Panel
    # Fields of «Mi cuenta» and of the organization's name (NUTRI-103).
    module AccountHelper
      ACCOUNT_CONTROLLERS = %w[accounts account_passwords].freeze

      # First error of a field as a whole sentence, from
      # `<scope>.<attribute>.<type>`: the generic messages don't agree in
      # Spanish with a feminine noun («La contraseña»).
      def panel_field_error(record, attribute, scope:)
        error = record.errors.where(attribute).first
        return unless error

        t("#{scope}.#{attribute}.#{error.type}", count: error.options[:count], default: error.full_message)
      end

      # The field that takes the focus after a refused submit; `order` is the
      # order on screen.
      def panel_first_invalid(record, order)
        order.find { |attribute| record.errors.include?(attribute) }
      end

      def account_page?
        ACCOUNT_CONTROLLERS.include?(controller_name)
      end
    end
  end
end
