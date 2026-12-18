# frozen_string_literal: true

require "rails_helper"

RSpec.describe AcceptInvitation do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, email: "ana@test.com") }
  let(:invitation) { create(:invitation, organization: organization, email: "ana@test.com", role: "coach") }

  def accept(inv = invitation, as: user)
    described_class.new(user: as, invitation: inv).call
  end

  it "creates the membership, marks the invitation accepted and makes the user a coach" do
    membership = accept

    expect(membership).to have_attributes(organization: organization, user: user, role: "coach")
    expect(invitation.reload).to have_attributes(accepted_by: user, status: "accepted")
    expect(user.reload).to be_coach
  end

  it "matches the email case-insensitively" do
    invitation.update_column(:email, "ANA@test.com")

    expect { accept }.to change(Membership, :count).by(1)
  end

  describe "the consent given with the acceptance (NUTRI-103)" do
    let(:now) { Time.zone.local(2026, 12, 18, 10) }

    def accept_with_consent
      described_class.new(user: user, invitation: invitation, consented_at: now).call
    end

    it "is saved on an account without one, also when it is already a coach" do
      user.update!(role: "coach")

      accept_with_consent

      expect(user.reload.consented_at).to eq(now)
    end

    it "never overwrites the one the account has" do
      user.update!(consented_at: 1.year.ago)

      expect { accept_with_consent }.not_to(change { user.reload.consented_at })
    end

    it "is not saved when the invitation is refused" do
      invitation.revoke!

      expect { accept_with_consent }.to raise_error(ActiveRecord::RecordInvalid)
      expect(user.reload.consented_at).to be_nil
    end

    it "stays empty for the callers that don't ask for it" do
      accept

      expect(user.reload.consented_at).to be_nil
    end
  end

  {
    expired: /caducado/, revoked: /revocada/, accepted: /ya se ha usado/
  }.each do |trait, message|
    it "rejects a #{trait} invitation" do
      inv = create(:invitation, trait, organization: organization, email: "ana@test.com")

      expect { accept(inv) }.to raise_error(ActiveRecord::RecordInvalid, message)
    end
  end

  it "rejects a user with another email" do
    expect { accept(as: create(:user, email: "other@test.com")) }
      .to raise_error(ActiveRecord::RecordInvalid, /otro email/)
  end

  it "rejects a user who is already a member" do
    create(:membership, organization: organization, user: user)

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /Ya eres miembro/)
    expect(invitation.reload.status).to eq("pending")
  end

  it "cannot be used twice" do
    accept

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /ya se ha usado/)
  end

  it "rejects an active client of the organization (NUTRI-044)" do
    create(:coach_client, :active, organization: organization, client: user)

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /Eres cliente de esta organización/)
    expect(organization.memberships.exists?(user_id: user.id)).to be(false)
  end

  it "lets a former (archived) client of the organization join as a member" do
    create(:coach_client, :active, :archived, organization: organization, client: user)

    expect { accept }.to change(Membership, :count).by(1)
  end
end
