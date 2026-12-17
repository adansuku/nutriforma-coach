# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: the recipes of a meal or nutrition day block.
RSpec.describe BlockRecipe, type: :model do
  let(:organization) { create(:organization) }
  let(:day) { create(:block, :nutrition_day, organization: organization) }
  let(:meal) { create(:block, :meal, organization: organization) }

  def row(block, **attributes)
    build(:block_recipe, block: block, **attributes)
  end

  def error_types(record, attribute)
    record.validate
    record.errors.details[attribute].pluck(:error)
  end

  it "is valid in a day with a meal type and in a meal without one" do
    expect(row(day, meal_type: "breakfast", time: "08:30", servings: 1.5, notes: "Sin azúcar")).to be_valid
    expect(row(meal, meal_type: nil)).to be_valid
  end

  it "requires a meal type in a nutrition day" do
    expect(error_types(row(day, meal_type: nil), :meal_type)).to include(:required_in_day)
    expect(error_types(row(day, meal_type: "  "), :meal_type)).to include(:required_in_day)
  end

  it "only takes the meal types of Meal::TYPES" do
    expect(error_types(row(meal, meal_type: "brunch"), :meal_type)).to include(:inclusion)
  end

  it "takes servings greater than 0 and up to 50" do
    expect(row(day, servings: 0.01)).to be_valid
    expect(row(day, servings: 50)).to be_valid
    expect(error_types(row(day, servings: 0), :servings)).to include(:greater_than)
    expect(error_types(row(day, servings: -1), :servings)).to include(:greater_than)
    expect(error_types(row(day, servings: 50.5), :servings)).to include(:less_than_or_equal_to)
    expect(error_types(row(day, servings: nil), :servings)).to include(:not_a_number)
  end

  it "takes a HH:MM time or none" do
    expect(row(day, time: nil)).to be_valid
    expect(row(day, time: "")).to be_valid
    expect(error_types(row(day, time: "25:00"), :time)).to include(:invalid)
    expect(error_types(row(day, time: "8:00"), :time)).to include(:invalid)
  end

  it "limits notes to 1000 characters" do
    expect(error_types(row(day, notes: "a" * 1001), :notes)).to include(:too_long)
  end

  it "only belongs to a meal or a nutrition day" do
    %i[nutrition_week week program].each do |kind|
      expect(error_types(row(create(:block, kind, organization: organization)), :block)).to include(:not_nutrition)
    end
    expect(error_types(row(create(:block, organization: organization)), :block)).to include(:not_nutrition)
  end

  it "goes away with its block" do
    created = create(:block_recipe, block: day)

    day.destroy!

    expect(described_class.exists?(created.id)).to be(false)
  end
end
