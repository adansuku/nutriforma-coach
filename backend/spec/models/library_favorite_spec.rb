# frozen_string_literal: true

require "rails_helper"

RSpec.describe LibraryFavorite, type: :model do
  it "has a valid factory" do
    expect(build(:library_favorite)).to be_valid
  end

  it { is_expected.to belong_to(:user) }

  it "accepts the three library item types" do
    expect(build(:library_favorite, item: create(:exercise))).to be_valid
    expect(build(:library_favorite, item: create(:recipe))).to be_valid
    expect(build(:library_favorite, item: create(:food))).to be_valid
  end

  it "rejects any other item type without loading it" do
    favorite = build(:library_favorite, item: nil, item_type: "User", item_id: create(:user).id)

    expect(favorite).not_to be_valid
    expect(favorite.errors[:item_type]).to be_present
  end

  it "rejects an unknown class name without raising" do
    favorite = build(:library_favorite, item: nil, item_type: "Nope", item_id: SecureRandom.uuid)

    expect(favorite).not_to be_valid
    expect(favorite.errors[:item_type]).to be_present
  end

  it "requires an existing item" do
    favorite = build(:library_favorite, item: nil, item_type: "Recipe", item_id: SecureRandom.uuid)

    expect(favorite).not_to be_valid
    expect(favorite.errors[:item]).to be_present
  end

  it "is unique per user and item" do
    existing = create(:library_favorite)
    duplicate = build(:library_favorite, user: existing.user, item: existing.item)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:item_id]).to be_present
  end

  it "lets another user favorite the same item" do
    existing = create(:library_favorite)

    expect(build(:library_favorite, item: existing.item)).to be_valid
  end

  it "enforces uniqueness in the database too" do
    existing = create(:library_favorite)
    duplicate = build(:library_favorite, user: existing.user, item: existing.item)

    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "is removed with its user" do
    favorite = create(:library_favorite)

    expect { favorite.user.destroy! }.to change(described_class, :count).by(-1)
  end
end
