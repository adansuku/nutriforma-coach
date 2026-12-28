# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: "duplicate from global" (or from the organization's own items).
RSpec.describe Library::DuplicateItem do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization).user }

  it "copies a global exercise into the organization as the user's draft" do
    source = create(:exercise, name: "Squat", sport: "strength", metrics: %w[sets reps], ai_origin: { "model" => "x" },
                               image_url: "https://img.test/a.jpg", image_origin: "stock", image_credit: "Unsplash")

    copy = described_class.call(source, organization: organization, user: user)

    expect(copy).to be_persisted
    expect(copy).to have_attributes(name: "Squat", organization: organization, created_by: user, status: "draft",
                                    copied_from_id: source.id, ai_origin: nil, sport: "strength",
                                    metrics: %w[sets reps], image_origin: "stock", image_credit: "Unsplash")
    expect(copy.id).not_to eq(source.id)
    expect(source.reload).to have_attributes(organization_id: nil, status: "published")
  end

  it "copies a recipe's ingredients (global foods referenced, not copied) and computes its macros" do
    oats = create(:food, kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10)
    source = create(:recipe, kcal: 999, base_servings: 1)
    create(:recipe_food, recipe: source, food: oats, quantity_g: 50, note: "rolled")

    copy = nil
    expect { copy = described_class.call(source, organization: organization, user: user) }
      .not_to change(Food, :count)

    expect(copy.recipe_foods.map { |rf| [ rf.food_id, rf.quantity_g, rf.note ] }).to eq([ [ oats.id, 50.0, "rolled" ] ])
    expect(copy.reload.kcal).to eq(190)
    expect(source.reload.kcal).to eq(999)
  end

  it "copies a food of the organization" do
    source = create(:food, :private_item, organization: organization, name: "Kefir", allergens: %w[lactosa])

    copy = described_class.call(source, organization: organization, user: user)

    expect(copy).to have_attributes(name: "Kefir", allergens: %w[lactosa], copied_from_id: source.id,
                                    organization: organization, status: "draft")
  end

  # PROVISIONAL (NUTRI-045): a global food may keep free-text allergens from
  # the backoffice, but a private food only takes the closed values. The copy
  # is refused rather than silently dropping allergen information.
  it "refuses to copy a global food whose allergens are outside the closed values" do
    source = create(:food, name: "Tofu", allergens: %w[soja])

    expect { described_class.call(source, organization: organization, user: user) }
      .to raise_error(ActiveRecord::RecordInvalid)
    expect(Food.where(copied_from_id: source.id)).to be_empty
  end
end
