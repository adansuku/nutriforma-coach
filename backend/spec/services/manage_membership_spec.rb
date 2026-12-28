# frozen_string_literal: true

require "rails_helper"

RSpec.describe ManageMembership do
  let(:organization) { create(:organization) }
  let!(:owner) { create(:membership, :owner, organization: organization) }
  let!(:assistant) { create(:membership, :assistant, organization: organization) }

  describe "#change_role!" do
    it "changes a member's role" do
      described_class.new(assistant).change_role!("coach")

      expect(assistant.reload.role).to eq("coach")
    end

    it "rejects an unknown role" do
      expect { described_class.new(assistant).change_role!("athlete") }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it "refuses to demote the last owner" do
      expect { described_class.new(owner).change_role!("coach") }
        .to raise_error(ActiveRecord::RecordInvalid, /al menos un propietario/)
      expect(owner.reload.role).to eq("owner")
    end

    it "lets an owner demote themself when another owner exists" do
      described_class.new(assistant).change_role!("owner")

      described_class.new(owner).change_role!("coach")

      expect(owner.reload.role).to eq("coach")
    end
  end

  describe "#remove!" do
    it "removes a member" do
      expect { described_class.new(assistant).remove! }.to change(Membership, :count).by(-1)
    end

    it "refuses to remove the last owner" do
      expect { described_class.new(owner).remove! }
        .to raise_error(ActiveRecord::RecordInvalid, /al menos un propietario/)
        .and not_change(Membership, :count)
    end

    it "drops the removed assistant's client assignments in this organization only (NUTRI-044)" do
      here = create(:coach_client_assistant, assistant: assistant.user,
                                             coach_client: create(:coach_client, organization: organization))
      elsewhere = create(:coach_client_assistant, assistant: assistant.user)

      described_class.new(assistant).remove!

      expect(CoachClientAssistant.exists?(here.id)).to be(false)
      expect(CoachClientAssistant.exists?(elsewhere.id)).to be(true)
    end
  end
end
