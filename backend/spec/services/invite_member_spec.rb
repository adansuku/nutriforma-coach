# frozen_string_literal: true

require "rails_helper"

RSpec.describe InviteMember do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }

  def invite(email: "new@test.com", role: "assistant")
    described_class.new(organization: organization, invited_by: owner, email: email, role: role).call
  end

  it "creates a pending invitation with a token, expiring in 7 days" do
    invitation = invite

    expect(invitation).to be_persisted
    expect(invitation).to have_attributes(status: "pending", role: "assistant", invited_by: owner)
    expect(invitation.token).to be_present
    expect(invitation.expires_at).to be_within(1.minute).of(7.days.from_now)
  end

  it "revokes the previous pending invitation for the same email" do
    first = invite(email: "New@Test.com")
    second = invite(email: "new@test.com", role: "coach")

    expect(first.reload.status).to eq("revoked")
    expect(organization.invitations.pending).to contain_exactly(second)
  end

  it "rejects an email that is already a member" do
    create(:membership, organization: organization, user: create(:user, email: "member@test.com"))

    expect { invite(email: "MEMBER@test.com") }
      .to raise_error(ActiveRecord::RecordInvalid, /ya pertenece a un miembro/)
  end

  it "does not revoke the previous invitation when the new one is invalid" do
    first = invite

    expect { invite(role: "owner") }.to raise_error(ActiveRecord::RecordInvalid)
    expect(first.reload.status).to eq("pending")
  end

  it "rejects an invalid email" do
    expect { invite(email: "nope") }.to raise_error(ActiveRecord::RecordInvalid, /email/i)
  end
end
