# frozen_string_literal: true

# How an exercise is prescribed (NUTRI-049), e.g. boxing → rounds,
# work_seconds, rest_seconds. Closed vocabulary: Sport::METRICS.
class AddMetricsToExercises < ActiveRecord::Migration[8.0]
  def change
    add_column :exercises, :metrics, :string, array: true, default: [], null: false
  end
end
