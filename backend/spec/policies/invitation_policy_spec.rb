# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvitationPolicy do
  let(:organization) { create(:organization) }
  let(:invitation) { create(:invitation, organization: organization) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  { "owner" => true, "coach" => false, "assistant" => false }.each do |role, allowed|
    describe "as #{role}" do
      let(:user) { member(role) }

      it "may list invitations: #{allowed}" do
        expect(described_class.new(user, organization).index?).to be(allowed)
      end

      it "may invite: #{allowed}" do
        expect(described_class.new(user, organization).create?).to be(allowed)
      end

      it "may revoke: #{allowed}" do
        expect(described_class.new(user, invitation).destroy?).to be(allowed)
      end
    end
  end

  describe "as a non-member" do
    let(:user) { create(:user) }

    it { expect(described_class.new(user, organization).index?).to be(false) }
    it { expect(described_class.new(user, organization).create?).to be(false) }
    it { expect(described_class.new(user, invitation).destroy?).to be(false) }
  end

  describe "by token" do
    it "lets anyone holding the token preview it" do
      expect(described_class.new(nil, invitation).preview?).to be(true)
    end

    it "requires an authenticated user to accept" do
      expect(described_class.new(create(:user), invitation).accept?).to be(true)
      expect(described_class.new(nil, invitation).accept?).to be(false)
    end
  end
end
