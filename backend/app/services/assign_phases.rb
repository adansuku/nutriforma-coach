# frozen_string_literal: true

# Bridges the pure Rules::PhaseAssigner/ViabilityCheck POROs with AR: computes
# and persists a Goal's Phase rows, and returns the viability result alongside
# it. Invoked synchronously right after Goal#create (see GoalsController).
class AssignPhases
  def initialize(goal)
    @goal = goal
  end

  def call
    viability = Rules::ViabilityCheck.call(@goal)

    ActiveRecord::Base.transaction do
      @goal.phases.destroy_all
      Rules::PhaseAssigner.call(@goal).each { |attrs| @goal.phases.create!(attrs) }
    end

    [ @goal, viability ]
  end
end
