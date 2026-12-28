# frozen_string_literal: true

require "rails_helper"

RSpec.describe Backoffice::ValuesHelper, type: :helper do
  it "labels a known value in Spanish" do
    expect(helper.value_label(:goal, "performance")).to eq("Rendimiento")
    expect(helper.value_label(:recipe_tag, "high_fiber")).to eq("Alta fibra")
    expect(helper.value_label(:food_source, "off")).to eq("Open Food Facts")
  end

  it "accepts symbols as values" do
    expect(helper.value_label(:equipment, :gym)).to eq("Gimnasio")
  end

  it "shows a value outside the vocabulary as typed" do
    expect(helper.value_label(:muscle_group, "empuje")).to eq("empuje")
  end

  it "returns nil for a blank value" do
    expect(helper.value_label(:level, nil)).to be_nil
    expect(helper.value_label(:level, "")).to be_nil
  end

  it "follows the current locale" do
    I18n.with_locale(:en) { expect(helper.value_label(:goal, "lose_fat")).to eq("Lose fat") }
  end
end
