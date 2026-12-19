# frozen_string_literal: true

# NUTRI-114: whether the automatic engine may prescribe a global exercise.
# Every existing row keeps being a candidate; the exercises loaded from
# db/catalog/exercises are created with `false`.
class AddEngineCandidateToExercises < ActiveRecord::Migration[8.1]
  def change
    add_column :exercises, :engine_candidate, :boolean, default: true, null: false
  end
end
