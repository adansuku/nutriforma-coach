# frozen_string_literal: true

require "rails_helper"

RSpec.describe CreateOrganization do
  let(:coach) { create(:user, :coach, name: "Laura") }

  it "creates the organization with the owner as its only member" do
    organization = described_class.new(owner: coach, name: "  Club Norte ").call

    expect(organization.name).to eq("Club Norte")
    expect(organization.memberships.pluck(:user_id, :role)).to eq([ [ coach.id, "owner" ] ])
  end

  it "defaults the name to the i18n 'Organización de <name>'" do
    expect(described_class.new(owner: coach).call.name).to eq("Organización de Laura")
  end

  it "falls back to the email when the owner has no name" do
    coach.update!(name: nil)

    expect(described_class.new(owner: coach, name: "").call.name).to eq("Organización de #{coach.email}")
  end

  it "keeps the default name within the length limit" do
    coach.update!(name: "x" * 200)

    expect(described_class.new(owner: coach).call.name.length).to eq(120)
  end
end
