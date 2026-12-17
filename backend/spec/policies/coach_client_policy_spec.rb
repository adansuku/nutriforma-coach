# frozen_string_literal: true

require "rails_helper"

# CoachClientPolicy applies the matrix cells view_clients, invite_clients,
# assign_plans and reassign_clients to the client's reach (NUTRI-044), and
# view_client_data for the client's file (NUTRI-050; the assistant's
# :read_only cell reaches the assigned clients, like :assigned).
RSpec.describe CoachClientPolicy do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:own_client) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:others_client) { create(:coach_client, :active, organization: organization, coach: other_coach) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def policy(user, record)
    described_class.new(user, record)
  end

  before { create(:coach_client_assistant, coach_client: own_client, assistant: assistant) }

  describe "collection actions (record = organization)" do
    {
      owner: { index?: true, create?: true, invite_for_another_coach?: true },
      coach: { index?: true, create?: true, invite_for_another_coach?: false },
      assistant: { index?: true, create?: false, invite_for_another_coach?: false }
    }.each do |role, expected|
      expected.each do |action, allowed|
        it "#{role} #{action} → #{allowed}" do
          expect(policy(public_send(role), organization).public_send(action)).to be(allowed)
        end
      end
    end

    it "denies everything to a non-member" do
      outsider = create(:user)

      %i[index? create? invite_for_another_coach?].each do |action|
        expect(policy(outsider, organization).public_send(action)).to be(false)
      end
    end
  end

  describe "member actions" do
    actions = %i[show? update? archive? manage_assistants? reassign? overview?]

    {
      owner: { own: [ true, true, true, true, true, true ], others: [ true, true, true, true, true, true ] },
      coach: { own: [ true, true, true, true, false, true ], others: [ false, false, false, false, false, false ] },
      assistant: { own: [ true, false, false, false, false, true ], others: [ false, false, false, false, false, false ] }
    }.each do |role, by_target|
      by_target.each do |target, results|
        actions.zip(results).each do |action, allowed|
          it "#{role} #{action} on #{target} client → #{allowed}" do
            record = target == :own ? own_client : others_client
            expect(policy(public_send(role), record).public_send(action)).to be(allowed)
          end
        end
      end
    end

    it "denies everything to a member of another organization" do
      outsider = create(:membership, :owner).user

      actions.each { |action| expect(policy(outsider, own_client).public_send(action)).to be(false) }
    end
  end

  describe "overview? for a client without assistants" do
    it "denies an assistant (read_only reaches only assigned clients) and the client themself" do
      expect(policy(assistant, others_client).overview?).to be(false)
      expect(policy(own_client.client, own_client).overview?).to be(false)
    end
  end

  describe "by code and client side" do
    it "lets anyone preview, and any authenticated user try to accept" do
      expect(policy(nil, own_client).preview?).to be(true)
      expect(policy(create(:user), own_client).accept?).to be(true)
      expect(policy(nil, own_client).accept?).to be(false)
    end

    it "lets only the client unlink" do
      expect(policy(own_client.client, own_client).unlink?).to be(true)
      expect(policy(coach, own_client).unlink?).to be(false)
      expect(policy(nil, own_client).unlink?).to be(false)
    end
  end

  describe "Scope" do
    let!(:invited) { create(:coach_client, organization: organization, coach: coach) }
    let!(:other_org_client) { create(:coach_client, :active) }

    def resolve(user)
      described_class::Scope.new(user, CoachClient.all).resolve
    end

    it "owner sees every client of the organization" do
      expect(resolve(owner)).to contain_exactly(own_client, others_client, invited)
    end

    it "coach sees only their own clients" do
      expect(resolve(coach)).to contain_exactly(own_client, invited)
    end

    it "assistant sees only the clients assigned to them" do
      expect(resolve(assistant)).to contain_exactly(own_client)
    end

    it "a non-member sees nothing" do
      expect(resolve(create(:user))).to be_empty
    end

    it "the owner of another organization sees only theirs" do
      other_owner = create(:membership, :owner, organization: other_org_client.organization).user

      expect(resolve(other_owner)).to contain_exactly(other_org_client)
    end

    it "an assistant assigned in another organization doesn't see it through this one" do
      create(:coach_client_assistant, coach_client: other_org_client, assistant: assistant)

      expect(resolve(assistant)).to contain_exactly(own_client)
    end
  end
end

RSpec.describe CoachPolicy do
  it "lets a user see only their own coach" do
    user = create(:user)

    expect(described_class.new(user, user).show?).to be(true)
    expect(described_class.new(user, create(:user)).show?).to be(false)
  end
end
