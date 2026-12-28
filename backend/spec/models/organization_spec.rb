# frozen_string_literal: true

require "rails_helper"

RSpec.describe Organization, type: :model do
  it "has a valid factory" do
    expect(build(:organization)).to be_valid
  end

  it { is_expected.to have_many(:memberships).dependent(:destroy) }
  it { is_expected.to have_many(:users).through(:memberships) }
  it { is_expected.to have_many(:invitations).dependent(:destroy) }
  it { is_expected.to have_many(:exercises).dependent(:restrict_with_error) }
  it { is_expected.to have_many(:recipes).dependent(:restrict_with_error) }
  it { is_expected.to have_many(:foods).dependent(:restrict_with_error) }
  it { is_expected.to have_many(:image_styles).dependent(:destroy) }
  it { is_expected.to validate_presence_of(:name) }

  it "validates the monthly image budget override (NUTRI-058): nil or non-negative" do
    expect(build(:organization, image_monthly_budget_usd: nil)).to be_valid
    expect(build(:organization, image_monthly_budget_usd: 0)).to be_valid
    expect(build(:organization, image_monthly_budget_usd: -1)).not_to be_valid
  end

  it "destroys its image styles and their previews with it (NUTRI-057)" do
    organization = create(:organization)
    style = create(:image_style, organization: organization)
    create(:image_generation, image_style: style, organization: organization)

    expect { organization.destroy! }
      .to change(ImageStyle, :count).by(-1).and change(ImageGeneration, :count).by(-1)
  end
  it { is_expected.to validate_length_of(:name).is_at_most(120) }

  describe ".search" do
    it "matches the name ignoring case and accents" do
      match = create(:organization, name: "Club Atlético Norte")
      create(:organization, name: "Estudio Sur")

      expect(described_class.search("atletico")).to contain_exactly(match)
    end

    it "treats LIKE wildcards literally" do
      create(:organization, name: "Club Norte")

      expect(described_class.search("%")).to be_empty
    end
  end
end
