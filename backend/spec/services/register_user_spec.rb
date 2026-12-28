# frozen_string_literal: true

require "rails_helper"

RSpec.describe RegisterUser do
  let(:base) { { email: "new@test.com", password: "password123", name: "Nora" } }

  it "registers an athlete by default, without organizations" do
    user = described_class.new(base).call

    expect(user.role).to eq("athlete")
    expect(user.memberships).to be_empty
  end

  it "registers a coach with a one-person organization as owner" do
    user = described_class.new(base.merge(role: "coach", organization_name: "Nora Training")).call

    expect(user).to be_coach
    expect(user.memberships.map { |m| [ m.organization.name, m.role ] }).to eq([ [ "Nora Training", "owner" ] ])
  end

  it "rejects any other role without creating anything" do
    expect { described_class.new(base.merge(role: "owner")).call }
      .to raise_error(ActiveRecord::RecordInvalid, /Tipo de cuenta/)
      .and not_change(User, :count)
  end

  context "with an invitation token" do
    let(:invitation) { create(:invitation, email: "new@test.com", role: "assistant") }

    it "registers and joins the organization with the invited role" do
      user = described_class.new(base.merge(invitation_token: invitation.token)).call

      expect(user).to be_coach
      expect(user.memberships.sole).to have_attributes(organization_id: invitation.organization_id, role: "assistant")
      expect(invitation.reload.status).to eq("accepted")
    end

    it "creates nothing when the token is unknown" do
      expect { described_class.new(base.merge(invitation_token: "nope")).call }
        .to raise_error(ActiveRecord::RecordInvalid, /no es válida/)
        .and not_change(User, :count)
    end

    it "creates nothing when the invitation is for another email (rolls back the user)" do
      invitation.update!(email: "someone@else.com")

      expect { described_class.new(base.merge(invitation_token: invitation.token)).call }
        .to raise_error(ActiveRecord::RecordInvalid, /otro email/)
        .and not_change(User, :count)
    end

    it "creates nothing when the invitation expired" do
      invitation.update!(expires_at: 1.minute.ago)

      expect { described_class.new(base.merge(invitation_token: invitation.token)).call }
        .to raise_error(ActiveRecord::RecordInvalid, /caducado/)
        .and not_change(User, :count)
    end
  end

  context "with a client invitation code (NUTRI-044)" do
    let(:coach_membership) { create(:membership, role: "coach") }
    let(:link) do
      create(:coach_client, email: "new@test.com",
                            organization: coach_membership.organization, coach: coach_membership.user)
    end

    it "registers an athlete who becomes the coach's client" do
      user = described_class.new(base.merge(invitation_code: link.code)).call

      expect(user.role).to eq("athlete")
      expect(link.reload).to have_attributes(status: "active", client_id: user.id)
      expect(user.active_coach_link).to eq(link)
    end

    it "registers a client as an athlete even when a coach role is requested" do
      user = described_class.new(base.merge(role: "coach", organization_name: "Mine", invitation_code: link.code)).call

      expect(user.role).to eq("athlete")
      expect(user.memberships).to be_empty
      expect(link.reload).to have_attributes(status: "active", client_id: user.id)
    end

    it "accepts the code in any case" do
      user = described_class.new(base.merge(invitation_code: link.code.downcase)).call

      expect(link.reload.client_id).to eq(user.id)
    end

    it "creates nothing when the code is unknown" do
      expect { described_class.new(base.merge(invitation_code: "NOPE2345")).call }
        .to raise_error(ActiveRecord::RecordInvalid, /código de invitación no es válido/)
        .and not_change(User, :count)
    end

    it "creates nothing when the code expired or is for another email" do
      expired = create(:coach_client, :expired)
      other = create(:coach_client, email: "someone@else.com")

      expect { described_class.new(base.merge(invitation_code: expired.code)).call }
        .to raise_error(ActiveRecord::RecordInvalid, /caducado/).and not_change(User, :count)
      expect { described_class.new(base.merge(invitation_code: other.code)).call }
        .to raise_error(ActiveRecord::RecordInvalid, /otro email/).and not_change(User, :count)
    end
  end
end
