# frozen_string_literal: true

module Backoffice
  # One way to write dates, weights and tab titles across /admin, staff and
  # coach panel alike (NUTRI-104). Formats come from the locale: long Spanish
  # dates ("24 de diciembre de 2026", never 24/12) and decimal comma.
  module FormatHelper
    def backoffice_date(value)
      return t("backoffice.shared.none") if value.nil?

      l(value.is_a?(Date) ? value : value.in_time_zone.to_date, format: :long)
    end

    # Date and time, for logs where the hour matters (staff support activity).
    def backoffice_datetime(value)
      return t("backoffice.shared.none") if value.nil?

      l(value.in_time_zone, format: :long)
    end

    # Kilos without the unit, one decimal at most: 78,4.
    def backoffice_kg(value)
      number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
    end

    def backoffice_weight(value)
      return t("backoffice.shared.none") if value.nil?

      t("backoffice.shared.kg", value: backoffice_kg(value))
    end

    # Every tab title ends in the brand suffix, added here once (the layouts
    # call it), whether or not the view's own title already carries it.
    def backoffice_page_title(title)
      title = title.presence || t("backoffice.layout.title")
      suffix = t("backoffice.layout.brand_suffix")
      title.end_with?(suffix) ? title : safe_join([ title, suffix ])
    end
  end
end
