# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalogable do
  it "scopes the AI-generated items (NUTRI-055)" do
    ai = create(:recipe, ai_origin: { "generation_id" => SecureRandom.uuid })
    create(:recipe)

    expect(Recipe.ai_generated).to eq([ ai ])
  end
end
