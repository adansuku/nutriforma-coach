# frozen_string_literal: true

require "rails_helper"

RSpec.describe InviteClient do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }

  def invite(by: coach, **args)
    described_class.new(organization: organization, invited_by: by, **args).call
  end

  it "creates an invited code-only link whose coach is the inviter" do
    link = invite

    expect(link).to be_persisted
    expect(link).to have_attributes(status: "invited", coach: coach, invited_by: coach, email: nil, client_id: nil)
    expect(link.code).to be_present
  end

  it "normalizes the email" do
    expect(invite(email: " Luis@Test.com ").email).to eq("luis@test.com")
  end

  it "treats a blank email as code-only" do
    expect(invite(email: "").email).to be_nil
  end

  it "rejects an invalid email" do
    expect { invite(email: "nope") }.to raise_error(ActiveRecord::RecordInvalid).and not_change(CoachClient, :count)
  end

  it "rejects the email of a member of the organization" do
    expect { invite(email: owner.email.upcase) }
      .to raise_error(ActiveRecord::RecordInvalid, /pertenece a un miembro/)
      .and not_change(CoachClient, :count)
  end

  it "rejects the email of a current client of the organization" do
    client = create(:coach_client, :active, organization: organization, coach: coach).client

    expect { invite(email: client.email) }
      .to raise_error(ActiveRecord::RecordInvalid, /ya es de un cliente/)
  end

  it "allows the email of a client of another organization" do
    client = create(:coach_client, :active).client

    expect(invite(email: client.email)).to be_persisted
  end

  it "revokes the previous pending invitation to the same email in the organization" do
    previous = invite(email: "luis@test.com")
    other_org = create(:coach_client, email: "luis@test.com")

    invite(by: owner, email: "luis@test.com")

    expect(previous.reload).to be_archived
    expect(other_org.reload).to be_invited
    expect(organization.coach_clients.pending.where(email: "luis@test.com").count).to eq(1)
  end

  it "does not let a coach revoke another coach's pending invitation to the same email" do
    other_coach = create(:membership, organization: organization, role: "coach").user
    colleague = invite(by: other_coach, email: "luis@test.com")

    mine = invite(email: "luis@test.com")

    expect(colleague.reload).to be_invited
    expect(mine).to be_invited
  end

  it "revokes the coach's own previous pending invitation to the same email" do
    previous = invite(email: "luis@test.com")

    invite(email: "luis@test.com")

    expect(previous.reload).to be_archived
  end

  it "keeps several code-only invitations open" do
    invite
    invite

    expect(organization.coach_clients.pending.count).to eq(2)
  end

  # NUTRI-075: staff in support mode invite with no User, as the owner.
  describe "without inviter (staff support mode)" do
    def staff_invite(**args)
      described_class.new(organization: organization, invited_by: nil, inviter_role: "owner", **args).call
    end

    it "creates the link for the named coach with no inviter" do
      link = staff_invite(coach_id: coach.id, email: "nuevo@test.com")

      expect(link).to be_persisted
      expect(link).to have_attributes(coach: coach, invited_by: nil, email: "nuevo@test.com")
    end

    it "requires a coach" do
      expect { staff_invite(email: "nuevo@test.com") }
        .to raise_error(ActiveRecord::RecordInvalid, /propietario o entrenador/)
        .and not_change(CoachClient, :count)
    end

    it "rejects an assistant as the coach" do
      expect { staff_invite(coach_id: assistant.id) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "revokes any coach's pending invitation of the same email, as the owner" do
      previous = invite(by: coach, email: "luis@test.com")

      staff_invite(coach_id: owner.id, email: "luis@test.com")

      expect(previous.reload).to be_archived
    end
  end

  describe "coach_id" do
    it "lets the inviter name another owner or coach member as the coach" do
      expect(invite(by: owner, coach_id: coach.id).coach).to eq(coach)
      expect(invite(by: coach, coach_id: owner.id).coach).to eq(owner)
    end

    it "uses the inviter when coach_id is their own id" do
      expect(invite(coach_id: coach.id).coach).to eq(coach)
    end

    it "rejects an assistant, an outsider or a malformed id" do
      [ assistant.id, create(:user).id, "not-a-uuid" ].each do |coach_id|
        expect { invite(by: owner, coach_id: coach_id) }
          .to raise_error(ActiveRecord::RecordInvalid, /propietario o entrenador/)
      end
      expect(CoachClient.count).to eq(0)
    end
  end
end
