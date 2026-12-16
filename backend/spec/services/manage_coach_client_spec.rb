# frozen_string_literal: true

require "rails_helper"

RSpec.describe ManageCoachClient do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:manager) { described_class.new(link) }

  describe "#update!" do
    it "reassigns to another owner/coach member" do
      manager.update!(coach_id: owner.id)

      expect(link.reload.coach).to eq(owner)
    end

    it "rejects reassigning to an assistant or a non-member" do
      [ assistant.id, create(:user).id ].each do |coach_id|
        expect { manager.update!(coach_id: coach_id) }.to raise_error(ActiveRecord::RecordInvalid, /propietario o entrenador/)
      end
      expect(link.reload.coach).to eq(coach)
    end

    it "toggles engine_plans" do
      manager.update!(engine_plans: true)
      expect(link.reload.engine_plans).to be(true)

      manager.update!(engine_plans: false)
      expect(link.reload.engine_plans).to be(false)
    end

    it "applies both changes or neither" do
      expect { manager.update!(coach_id: assistant.id, engine_plans: true) }.to raise_error(ActiveRecord::RecordInvalid)

      expect(link.reload).to have_attributes(coach_id: coach.id, engine_plans: false)
    end

    it "keeps absent values" do
      manager.update!

      expect(link.reload).to have_attributes(coach_id: coach.id, engine_plans: false)
    end

    it "refuses changes to an archived client" do
      link.update!(status: "archived", archived_at: Time.current)

      expect { manager.update!(engine_plans: true) }.to raise_error(ActiveRecord::RecordInvalid, /archivado/)
    end
  end

  describe "#archive!" do
    it "ends an active relationship" do
      freeze_time do
        manager.archive!

        expect(link.reload).to have_attributes(status: "archived", archived_at: Time.current)
        expect(link.client.active_coach_link).to be_nil
      end
    end

    it "revokes an invitation: its code can no longer be accepted" do
      invited = create(:coach_client, organization: organization, coach: coach)
      described_class.new(invited).archive!

      expect { AcceptClientInvitation.new(user: create(:user), coach_client: invited.reload).call }
        .to raise_error(ActiveRecord::RecordInvalid, /ya no está disponible/)
    end

    it "rejects archiving twice" do
      manager.archive!

      expect { manager.archive! }.to raise_error(ActiveRecord::RecordInvalid, /archivado/)
    end
  end

  describe "assistants" do
    it "assigns an assistant member, idempotently" do
      manager.add_assistant!(assistant.id)
      manager.add_assistant!(assistant.id)

      expect(link.reload.assistants).to eq([ assistant ])
    end

    it "rejects a coach, a non-member or a malformed id" do
      [ owner.id, create(:user).id, "nope" ].each do |user_id|
        expect { manager.add_assistant!(user_id) }.to raise_error(ActiveRecord::RecordInvalid, /asistente de la organización/)
      end
      expect(link.reload.assistants).to be_empty
    end

    it "rejects an assistant of another organization" do
      outsider = create(:membership, :assistant).user

      expect { manager.add_assistant!(outsider.id) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "removes an assistant, idempotently" do
      manager.add_assistant!(assistant.id)

      manager.remove_assistant!(assistant.id)
      manager.remove_assistant!(assistant.id)
      manager.remove_assistant!("nope")

      expect(link.reload.assistants).to be_empty
    end
  end
end
