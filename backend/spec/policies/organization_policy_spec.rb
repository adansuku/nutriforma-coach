# frozen_string_literal: true

require "rails_helper"

RSpec.describe OrganizationPolicy do
  let(:organization) { create(:organization) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  {
    "owner" => { show?: true, update?: true },
    "coach" => { show?: true, update?: false },
    "assistant" => { show?: true, update?: false }
  }.each do |role, expectations|
    describe "as #{role}" do
      subject(:policy) { described_class.new(member(role), organization) }

      expectations.each do |query, allowed|
        it { expect(policy.public_send(query)).to be(allowed) }
      end
    end
  end

  describe "as a non-member (athlete or coach of another organization)" do
    subject(:policy) { described_class.new(create(:user), organization) }

    it { expect(policy.show?).to be(false) }
    it { expect(policy.update?).to be(false) }
  end

  it "lets any authenticated user list their own organizations" do
    expect(described_class.new(create(:user), Organization).index?).to be(true)
    expect(described_class.new(nil, Organization).index?).to be(false)
  end
end
