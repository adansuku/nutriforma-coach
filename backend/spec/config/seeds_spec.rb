# frozen_string_literal: true

require "rails_helper"

# Regression: `db:prepare` seeds a freshly created test DB (as in CI). The
# catalog must not be seeded there or its rows leak into every example.
RSpec.describe "db/seeds.rb" do
  it "does not seed the catalog in the test environment" do
    expect { Rails.application.load_seed }
      .not_to change { [ Food.count, Exercise.count, Recipe.count ] }
  end
end
