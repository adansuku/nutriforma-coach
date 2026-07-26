# frozen_string_literal: true

# Re-runs lib/tasks/catalog.rake's `catalog:seed` (and its prerequisites)
# inside the current example's transaction. Rake marks a task — and each of
# its prerequisites — as already-invoked per process, so `reenable` on the
# aggregate task alone is not enough: foods/exercises/recipes must each be
# reenabled too, or the second example in a run gets an empty catalog.
module CatalogSeedHelper
  def seed_catalog!
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:seed")

    reenable_recursively(Rake::Task["catalog:seed"])
    Rake::Task["catalog:seed"].invoke
  end

  private

  # Walks the full prerequisite graph, not just direct prerequisites — stays
  # correct if catalog.rake's tasks ever gain their own nested prerequisites.
  def reenable_recursively(task)
    task.prerequisite_tasks.each { |t| reenable_recursively(t) }
    task.reenable
  end
end

RSpec.configure do |config|
  config.include CatalogSeedHelper
end
