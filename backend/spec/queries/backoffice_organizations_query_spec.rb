# frozen_string_literal: true

require "rails_helper"

RSpec.describe BackofficeOrganizationsQuery do
  it "returns member count and the first owner's email, newest first" do
    older = create(:organization, name: "Older", created_at: 2.days.ago)
    create(:membership, :owner, organization: older, user: create(:user, email: "first@test.com"), created_at: 2.days.ago)
    create(:membership, :owner, organization: older, user: create(:user, email: "second@test.com"))
    create(:membership, :assistant, organization: older)
    newer = create(:organization, name: "Newer")

    result = described_class.new.call

    expect(result.map(&:name)).to eq(%w[Newer Older])
    expect(result.map { |o| [ o.members_count, o.owner_email ] }).to eq([ [ 0, nil ], [ 3, "first@test.com" ] ])
    expect(result.first).to eq(newer)
  end

  it "filters by name" do
    create(:organization, name: "Club Norte")
    create(:organization, name: "Estudio Sur")

    expect(described_class.new.call(term: "norte").map(&:name)).to eq([ "Club Norte" ])
  end
end
