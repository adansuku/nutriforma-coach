# frozen_string_literal: true

require "rails_helper"

RSpec.describe AccountPolicy do
  let(:user) { create(:user, :coach) }

  it "lets a user see, edit and export their own account" do
    policy = described_class.new(user, user)

    expect([ policy.show?, policy.update?, policy.export? ]).to all(be(true))
  end

  it "denies another user, even with the same organization" do
    other = create(:user, :coach)
    organization = create(:organization)
    [ user, other ].each { |member| create(:membership, :owner, organization: organization, user: member) }
    policy = described_class.new(other, user)

    expect([ policy.show?, policy.update?, policy.export? ]).to all(be(false))
  end
end
