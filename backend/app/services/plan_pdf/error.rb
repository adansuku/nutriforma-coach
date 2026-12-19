# frozen_string_literal: true

module PlanPdf
  # A PDF of a plan that can't be made (NUTRI-039). `code` is the i18n key
  # under `plan_pdf.errors` (invalid_dates, to_before_from, range_too_long,
  # invalid_include, nothing_planned, client_not_active); the message is its
  # translation, ready to show.
  class Error < StandardError
    attr_reader :code

    def initialize(code, **interpolations)
      @code = code.to_s
      super(I18n.t("plan_pdf.errors.#{code}", **interpolations))
    end
  end
end
