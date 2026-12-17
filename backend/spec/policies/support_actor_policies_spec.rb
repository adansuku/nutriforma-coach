# frozen_string_literal: true

require "rails_helper"

# Staff support mode (NUTRI-075): the organization policies treat a
# SupportActor as the owner of its organization and as nobody anywhere else.
RSpec.describe "Organization policies with a SupportActor" do
  let(:organization) { create(:organization) }
  let(:other) { create(:organization) }
  let(:actor) { SupportActor.new(admin: create(:admin), organization: organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:other_coach) { create(:membership, organization: other, role: "owner").user }

  def library(org, item: nil, status: nil)
    LibraryItemPolicy::Context.new(organization: org, item: item, status: status)
  end

  describe "in its organization" do
    it "has every owner right over clients" do
      link = create(:coach_client, :active, organization: organization, coach: coach)
      policy = CoachClientPolicy.new(actor, link)

      expect(CoachClientPolicy.new(actor, organization)).to have_attributes(index?: true, create?: true,
                                                                             invite_for_another_coach?: true)
      expect(policy).to have_attributes(show?: true, update?: true, archive?: true, overview?: true, reassign?: true)
      expect(ClientCalendarPolicy.new(actor, link)).to have_attributes(show?: true, edit?: true)
    end

    it "manages members, invitations and the organization" do
      membership = organization.memberships.find_by(user: coach)

      expect(MembershipPolicy.new(actor, membership)).to have_attributes(index?: true, update?: true, destroy?: true)
      expect(InvitationPolicy.new(actor, organization)).to have_attributes(index?: true, create?: true)
      expect(OrganizationPolicy.new(actor, organization)).to have_attributes(show?: true, update?: true)
    end

    it "publishes and deletes in the library, including items of a coach" do
      item = create(:recipe, :draft, organization: organization, created_by: coach)

      expect(LibraryItemPolicy.new(actor, library(organization, status: "published")).create?).to be(true)
      expect(LibraryItemPolicy.new(actor, library(organization, item: item, status: "published")).update?).to be(true)
      expect(LibraryItemPolicy.new(actor, library(organization, item: item)).destroy?).to be(true)
    end
  end

  describe "in another organization" do
    it "has no right at all" do
      link = create(:coach_client, :active, organization: other, coach: other_coach)

      expect(CoachClientPolicy.new(actor, other)).to have_attributes(index?: false, create?: false)
      expect(CoachClientPolicy.new(actor, link)).to have_attributes(show?: false, archive?: false, overview?: false)
      expect(InvitationPolicy.new(actor, other).create?).to be(false)
      expect(OrganizationPolicy.new(actor, other).show?).to be(false)
      expect(LibraryItemPolicy.new(actor, library(other)).index?).to be(false)
    end
  end

  describe CoachClientPolicy::Scope do
    it "resolves every client of its organization and none of another" do
      mine = create(:coach_client, organization: organization, coach: coach)
      archived = create(:coach_client, :archived, organization: organization, coach: coach)
      create(:coach_client, organization: other, coach: other_coach)

      expect(described_class.new(actor, CoachClient.all).resolve).to contain_exactly(mine, archived)
    end
  end
end
