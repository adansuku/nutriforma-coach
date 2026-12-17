# frozen_string_literal: true

require "rails_helper"

RSpec.describe SupportActor do
  let(:admin) { create(:admin, name: "Sara Staff", email: "sara@nutriforma.test") }
  let(:organization) { create(:organization) }
  let(:other) { create(:organization) }
  let(:actor) { described_class.new(admin: admin, organization: organization) }

  it "has no account id and is support" do
    expect(actor.id).to be_nil
    expect(actor).to be_support
  end

  it "is the owner of its organization only" do
    expect(actor.role_in(organization)).to eq("owner")
    expect(actor.role_in(other)).to be_nil
    expect(actor.role_in(nil)).to be_nil
  end

  it "lists its one organization role" do
    expect(actor.organization_roles).to eq([ [ organization.id, "owner" ] ])
  end

  it "takes the name and email of the admin" do
    expect(actor).to have_attributes(name: "Sara Staff", email: "sara@nutriforma.test")
  end
end
