# frozen_string_literal: true

module Calendar
  # A calendar operation that can't run (NUTRI-048). `code` is the i18n key
  # under `errors.calendar` (client_not_active, allergen_conflict…) and the
  # message is its translation; `details` carries what the client needs to
  # show (the blocked recipes of an allergen conflict). Controllers map it
  # to 422 `{ error:, code:, details: }`.
  class Error < StandardError
    attr_reader :code, :details

    def initialize(code, details: {}, **interpolations)
      @code = code.to_s
      @details = details
      super(I18n.t("errors.calendar.#{code}", **interpolations))
    end
  end
end
