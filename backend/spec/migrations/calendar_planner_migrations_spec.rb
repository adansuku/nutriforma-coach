# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261217160000_create_calendar_operations.rb")
require Rails.root.join("db/migrate/20261217160100_add_planner_columns_to_plans.rb")

# NUTRI-048: both migrations are additive and reversible. Their `change`
# is recorded (not run) and inverted, which raises IrreversibleMigration if
# any step had no automatic `down`.
RSpec.describe "NUTRI-048 migrations" do
  def inverted_commands(migration_class)
    recorder = ActiveRecord::Migration::CommandRecorder.new(ActiveRecord::Base.connection)
    migration = migration_class.new
    allow(migration).to receive(:connection).and_return(recorder)
    previous = ActiveRecord::Migration.verbose
    ActiveRecord::Migration.verbose = false
    recorder.revert { migration.change }
    recorder.commands.map(&:first)
  ensure
    ActiveRecord::Migration.verbose = previous
  end

  it "reverts calendar_operations by dropping only that table" do
    expect(inverted_commands(CreateCalendarOperations)).to eq(%i[remove_index drop_table])
  end

  it "reverts the planner columns by removing only what it added" do
    commands = inverted_commands(AddPlannerColumnsToPlans)

    expect(commands.uniq).to contain_exactly(:remove_column, :remove_reference)
  end
end
