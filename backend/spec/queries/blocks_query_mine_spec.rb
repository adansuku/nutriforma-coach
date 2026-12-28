# frozen_string_literal: true

require "rails_helper"

# BlocksQuery's `mine` filter: the user's own blocks; none for the staff's
# support actor, never the blocks without author (NUTRI-075).
RSpec.describe BlocksQuery do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }

  before do
    create(:block, organization: organization, name: "Mine", created_by: coach)
    create(:block, organization: organization, name: "No author", created_by: nil)
  end

  def names(user, **filters)
    described_class.new(organization: organization, user: user).call(filters).map(&:name)
  end

  it "keeps only the user's blocks" do
    expect(names(coach, mine: "true")).to eq([ "Mine" ])
  end

  it "keeps none for a support actor, and lists everything without the filter" do
    actor = SupportActor.new(admin: create(:admin), organization: organization)

    expect(names(actor, mine: "true")).to be_empty
    expect(names(actor)).to eq([ "Mine", "No author" ])
  end
end
