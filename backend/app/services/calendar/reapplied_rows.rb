# frozen_string_literal: true

module Calendar
  # The rows a reapplied operation created that are still on the calendar
  # (NUTRI-048). `replace_with(writer)` removes them through the writer
  # (snapshot; completed ones are kept and reported) and returns what the
  # new content must skip: dates with a completed session, and date+type
  # pairs with a completed meal.
  class ReappliedRows
    Skip = Data.define(:session_dates, :meal_slots) do
      def session?(draft)
        session_dates.include?(draft.date)
      end

      def meal?(draft)
        meal_slots.include?([ draft.date, draft.type ])
      end
    end

    def initialize(items, created)
      @items = items
      @ids = { session: Array(created["sessions"]).to_set, meal: Array(created["meals"]).to_set }
    end

    def replace_with(writer)
      completed = { session: [], meal: [] }
      %i[session meal].each do |kind|
        @items.each_item(kind) do |date, item|
          next unless @ids[kind].include?(item.id)

          completed[kind] << (kind == :session ? date : [ date, item.type ]) if @items.completed?(item)
          writer.remove(kind, date, item)
        end
      end
      Skip.new(session_dates: completed[:session].to_set, meal_slots: completed[:meal].to_set)
    end
  end
end
