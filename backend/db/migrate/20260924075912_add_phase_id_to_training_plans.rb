class AddPhaseIdToTrainingPlans < ActiveRecord::Migration[8.0]
  def change
    add_reference :training_plans, :phase, type: :uuid, foreign_key: true, null: true
  end
end
