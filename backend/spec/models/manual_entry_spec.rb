# frozen_string_literal: true

require "rails_helper"

RSpec.describe ManualEntry, type: :model do
  subject(:entry) { build(:manual_entry) }

  it { is_expected.to validate_presence_of(:title) }
  it { is_expected.to validate_presence_of(:body) }
  it { is_expected.to validate_inclusion_of(:category).in_array(described_class::CATEGORIES) }

  it "rejects a negative, decimal or blank position" do
    [ -1, 1.5, nil ].each do |position|
      entry.position = position
      expect(entry).not_to be_valid
    end
  end

  it "allows many entries without key but not a repeated one" do
    create(:manual_entry, key: nil)
    create(:manual_entry, key: "a")

    expect(build(:manual_entry, key: nil)).to be_valid
    expect(build(:manual_entry, key: "a")).not_to be_valid
  end

  it "orders by category list, then position, then title" do
    last = create(:manual_entry, category: "operations", position: 0)
    second = create(:manual_entry, category: "training", position: 1, title: "A")
    third = create(:manual_entry, category: "training", position: 1, title: "B")
    first = create(:manual_entry, category: "training", position: 0, title: "Z")

    expect(described_class.in_reading_order.to_a).to eq([ first, second, third, last ])
  end
end
