# frozen_string_literal: true

require "rails_helper"

RSpec.describe Invitation, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  it "has a valid factory" do
    expect(build(:invitation)).to be_valid
  end

  it { is_expected.to belong_to(:organization) }
  # Optional since NUTRI-075: staff in support mode invite with no User.
  it { is_expected.to belong_to(:invited_by).class_name("User").optional }

  it "is valid without an inviter (staff support mode)" do
    expect(create(:invitation, invited_by: nil)).to be_persisted
  end

  it "serializes an invitation without inviter" do
    expect(InvitationSerializer.call(create(:invitation, invited_by: nil))).to include(invited_by_id: nil)
  end
  it { is_expected.to belong_to(:accepted_by).class_name("User").optional }
  it { is_expected.to validate_inclusion_of(:role).in_array(described_class::ROLES) }
  it { is_expected.to validate_presence_of(:email) }

  it "only invites coaches and assistants" do
    expect(described_class::ROLES).to eq(%w[coach assistant])
    expect(build(:invitation, role: "owner")).not_to be_valid
  end

  it "rejects a malformed email" do
    expect(build(:invitation, email: "not-an-email")).not_to be_valid
  end

  it "normalizes the email (strip + downcase)" do
    expect(create(:invitation, email: "  Ana@Test.COM ").email).to eq("ana@test.com")
  end

  it "generates a unique token on create" do
    a = create(:invitation)
    b = create(:invitation)

    expect(a.token).to be_present
    expect(a.token).not_to eq(b.token)
  end

  it "expires in 7 days by default" do
    freeze_time do
      expect(create(:invitation).expires_at).to eq(7.days.from_now)
    end
  end

  describe "#status and .pending" do
    let!(:pending) { create(:invitation) }
    let!(:expired) { create(:invitation, :expired) }
    let!(:revoked) { create(:invitation, :revoked) }
    let!(:accepted) { create(:invitation, :accepted) }

    it "reports each status" do
      expect([ pending, expired, revoked, accepted ].map(&:status))
        .to eq(%w[pending expired revoked accepted])
    end

    it "scopes only the pending ones" do
      expect(described_class.pending).to contain_exactly(pending)
    end
  end

  describe "#revoke!" do
    it "revokes a pending invitation" do
      invitation = create(:invitation)

      invitation.revoke!

      expect(invitation.reload.status).to eq("revoked")
    end

    it "refuses to revoke an accepted invitation with an i18n reason" do
      invitation = create(:invitation, :accepted)

      expect { invitation.revoke! }.to raise_error(ActiveRecord::RecordInvalid, /ya se ha usado/)
    end
  end
end
