# frozen_string_literal: true

# Order of a user's plan list (NUTRI-048): the plans already started
# (starts_on <= today, or a legacy plan without starts_on) first, the latest
# start first, then the highest week; the upcoming ones after, the nearest
# first. A coach may lay weeks ahead, and the app opens the first plan of
# the list: it must be the current one, not the furthest future week. For a
# user with only engine plans (they start when generated) the order is the
# same as before (week desc).
module PlanListOrder
  extend ActiveSupport::Concern

  class_methods do
    def current_first(today)
      started = sanitize_sql_array([ "(#{table_name}.starts_on IS NULL OR #{table_name}.starts_on <= ?)", today ])
      order(Arel.sql("CASE WHEN #{started} THEN 0 ELSE 1 END"),
            Arel.sql("CASE WHEN #{started} THEN #{table_name}.starts_on END DESC NULLS LAST"),
            Arel.sql("CASE WHEN #{started} THEN NULL ELSE #{table_name}.starts_on END ASC"),
            Arel.sql("#{table_name}.week DESC"), Arel.sql("#{table_name}.created_at DESC"))
    end
  end
end
