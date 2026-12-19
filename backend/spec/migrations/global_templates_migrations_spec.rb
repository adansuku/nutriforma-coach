# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261219110000_add_global_templates_to_blocks.rb")
require Rails.root.join("db/migrate/20261219110100_add_engine_candidate_to_exercises.rb")

# NUTRI-114: both migrations are additive and reversible. Their `change` is
# recorded (not run) and inverted.
RSpec.describe "NUTRI-114 migrations" do
  def inverted_commands(migration_class)
    recorder = ActiveRecord::Migration::CommandRecorder.new(ActiveRecord::Base.connection)
    migration = migration_class.new
    allow(migration).to receive(:connection).and_return(recorder)
    ActiveRecord::Migration.suppress_messages { recorder.revert { migration.change } }
    recorder.commands.map { |command| command.first(2).map { |part| Array(part).first } + [ Array(command[1])[1] ] }
  end

  it "reverts the blocks by putting NOT NULL back and removing only the key" do
    expect(inverted_commands(AddGlobalTemplatesToBlocks))
      .to eq([ [ :remove_index, :blocks, :catalog_key ], [ :remove_column, :blocks, :catalog_key ],
               [ :change_column_null, :blocks, :organization_id ] ])
  end

  it "reverts the exercises by removing only the column" do
    expect(inverted_commands(AddEngineCandidateToExercises)).to eq([ [ :remove_column, :exercises, :engine_candidate ] ])
  end
end
