# frozen_string_literal: true

require "rails_helper"

RSpec.describe MembershipPolicy do
  let(:organization) { create(:organization) }
  let(:target) { create(:membership, :assistant, organization: organization) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  {
    "owner" => { index?: true, update?: true, destroy?: true },
    "coach" => { index?: true, update?: false, destroy?: false },
    "assistant" => { index?: true, update?: false, destroy?: false }
  }.each do |role, expectations|
    describe "as #{role}" do
      let(:user) { member(role) }

      it "may list members: #{expectations[:index?]}" do
        expect(described_class.new(user, organization).index?).to be(expectations[:index?])
      end

      it "may change a role: #{expectations[:update?]}" do
        expect(described_class.new(user, target).update?).to be(expectations[:update?])
      end

      it "may remove a member: #{expectations[:destroy?]}" do
        expect(described_class.new(user, target).destroy?).to be(expectations[:destroy?])
      end
    end
  end

  describe "as a non-member" do
    let(:user) { create(:user) }

    it { expect(described_class.new(user, organization).index?).to be(false) }
    it { expect(described_class.new(user, target).update?).to be(false) }
    it { expect(described_class.new(user, target).destroy?).to be(false) }
  end

  it "uses the user's role in the record's organization, not in another one" do
    owner_elsewhere = create(:membership, :owner).user
    create(:membership, :assistant, organization: organization, user: owner_elsewhere)

    expect(described_class.new(owner_elsewhere, target).update?).to be(false)
  end
end
