# frozen_string_literal: true

require "rails_helper"

RSpec.describe User, type: :model do
  it "has a valid factory" do
    expect(build(:user)).to be_valid
  end

  it { is_expected.to have_one(:profile).dependent(:destroy) }
  it { is_expected.to validate_inclusion_of(:subscription).in_array(described_class::SUBSCRIPTIONS) }

  it "defaults subscription to free" do
    expect(create(:user).subscription).to eq("free")
  end

  describe "role (NUTRI-043)" do
    it { is_expected.to validate_inclusion_of(:role).in_array(described_class::ROLES) }
    it { is_expected.to have_many(:memberships).dependent(:destroy) }
    it { is_expected.to have_many(:organizations).through(:memberships) }

    it "defaults to athlete" do
      expect(create(:user).role).to eq("athlete")
      expect(create(:user)).not_to be_coach
    end

    it "is coach with the :coach trait" do
      expect(create(:user, :coach)).to be_coach
    end
  end

  it { is_expected.to have_many(:library_favorites).dependent(:destroy) }

  describe "coach links (NUTRI-044)" do
    it { is_expected.to have_many(:coached_clients).class_name("CoachClient").dependent(:destroy) }
    it { is_expected.to have_many(:coach_links).class_name("CoachClient").dependent(:destroy) }
    it { is_expected.to have_many(:sent_client_invitations).class_name("CoachClient").dependent(:nullify) }
    it { is_expected.to have_many(:client_assignments).class_name("CoachClientAssistant").dependent(:destroy) }

    let(:user) { create(:user) }

    it "has no active coach link and is not coach-managed by default" do
      expect(user.active_coach_link).to be_nil
      expect(user).not_to be_coach_managed_plans
    end

    it "is coach-managed with an active link whose engine plans are off" do
      link = create(:coach_client, :active, client: user)

      expect(user.active_coach_link).to eq(link)
      expect(user).to be_coach_managed_plans
    end

    it "is not coach-managed when the coach enabled the engine" do
      create(:coach_client, :active, client: user, engine_plans: true)

      expect(user).not_to be_coach_managed_plans
    end

    it "ignores archived links" do
      create(:coach_client, :active, :archived, client: user)

      expect(user.active_coach_link).to be_nil
      expect(user).not_to be_coach_managed_plans
    end

    it "can delete an account that is a coach, a client, an assistant and an inviter" do
      organization = create(:organization)
      coached = create(:coach_client, :active, organization: organization, coach: user)
      create(:coach_client_assistant, coach_client: coached)
      create(:coach_client, :active, organization: organization, client: user)
      invited_for_other = create(:coach_client, organization: organization, invited_by: user)
      create(:coach_client_assistant, assistant: user)

      expect { user.destroy! }.to change(CoachClient, :count).by(-2)
      expect(invited_for_other.reload.invited_by_id).to be_nil
      expect(CoachClientAssistant.where(assistant_id: user.id)).to be_empty
    end
  end

  describe "organization roles (NUTRI-075)" do
    let(:user) { create(:user, :coach) }
    let(:organization) { create(:organization) }
    let(:other) { create(:organization) }

    before { create(:membership, :owner, organization: organization, user: user) }

    it "answers the membership role in an organization, nil elsewhere" do
      expect(user.role_in(organization)).to eq("owner")
      expect(user.role_in(other)).to be_nil
      expect(user.role_in(nil)).to be_nil
    end

    it "lists every [organization_id, role]" do
      create(:membership, :assistant, organization: other, user: user)

      expect(user.organization_roles).to contain_exactly([ organization.id, "owner" ], [ other.id, "assistant" ])
    end

    it "is never the staff's support actor" do
      expect(user).not_to be_support
    end
  end
end
