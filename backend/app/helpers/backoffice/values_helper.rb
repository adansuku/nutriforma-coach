# frozen_string_literal: true

module Backoffice
  # Display labels for closed vocabularies stored as English keys (goal,
  # level, recipe tags, food source…). The backoffice never shows the raw key
  # (NUTRI-071): it looks it up under `backoffice.values.<kind>.<value>`.
  # A value outside the vocabulary (free-text columns typed by staff) is shown
  # as typed.
  module ValuesHelper
    def value_label(kind, value)
      return if value.blank?

      t("backoffice.values.#{kind}.#{value}", default: value.to_s)
    end
  end
end
