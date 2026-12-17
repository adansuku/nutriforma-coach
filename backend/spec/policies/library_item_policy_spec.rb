# frozen_string_literal: true

require "rails_helper"

# LibraryItemPolicy applies the matrix cells edit_library / publish_library
# to an organization's library (NUTRI-045): every role × every action.
RSpec.describe LibraryItemPolicy do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:outsider) { create(:user, :coach) }

  let(:coach_draft) { create(:recipe, :draft, organization: organization, created_by: coach) }
  let(:coach_published) { create(:recipe, organization: organization, created_by: coach) }
  let(:others_draft) { create(:recipe, :draft, organization: organization, created_by: other_coach) }
  let(:orphan_draft) { create(:recipe, :draft, organization: organization, created_by: nil) }
  let(:global_published) { create(:recipe) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def allowed?(user, action, item: nil, status: nil)
    context = LibraryItemPolicy::Context.new(organization: organization, item: item, status: status)
    described_class.new(user, context).public_send(action)
  end

  it "resolves to itself through Pundit" do
    context = LibraryItemPolicy::Context.new(organization: organization)

    expect(Pundit::PolicyFinder.new(context).policy).to eq(described_class)
  end

  describe "collection actions" do
    {
      owner: { index?: true, create_draft: true, create_published: true },
      coach: { index?: true, create_draft: true, create_published: true },
      assistant: { index?: true, create_draft: true, create_published: false },
      outsider: { index?: false, create_draft: false, create_published: false }
    }.each do |role, expected|
      it "#{role}: index? → #{expected[:index?]}" do
        expect(allowed?(public_send(role), :index?)).to be(expected[:index?])
      end

      it "#{role}: create a draft (no status or 'draft') → #{expected[:create_draft]}" do
        expect(allowed?(public_send(role), :create?)).to be(expected[:create_draft])
        expect(allowed?(public_send(role), :create?, status: "draft")).to be(expected[:create_draft])
      end

      it "#{role}: create published → #{expected[:create_published]}" do
        expect(allowed?(public_send(role), :create?, status: "published")).to be(expected[:create_published])
      end
    end
  end

  describe "read actions (show?, favorite?)" do
    {
      owner: true, coach: true, other_coach: true, assistant: true, outsider: false
    }.each do |role, expected|
      it "#{role} → #{expected} on an organization item and a published global item" do
        %i[show? favorite?].each do |action|
          expect(allowed?(public_send(role), action, item: others_draft)).to be(expected)
          expect(allowed?(public_send(role), action, item: global_published)).to be(expected)
        end
      end
    end

    it "denies a global draft and another organization's item even to the owner" do
      foreign = create(:recipe, organization: create(:organization))

      expect(allowed?(owner, :show?, item: create(:recipe, :draft))).to be(false)
      expect(allowed?(owner, :show?, item: foreign)).to be(false)
      expect(allowed?(owner, :duplicate?, item: foreign)).to be(false)
    end
  end

  describe "update? without a status change" do
    # item => expected per role
    {
      coach_draft: { owner: true, coach: true, other_coach: true, assistant: true, outsider: false },
      coach_published: { owner: true, coach: true, other_coach: true, assistant: false, outsider: false },
      others_draft: { owner: true, coach: true, other_coach: true, assistant: true, outsider: false },
      global_published: { owner: false, coach: false, other_coach: false, assistant: false, outsider: false }
    }.each do |item, by_role|
      by_role.each do |role, expected|
        it "#{role} on #{item} → #{expected}" do
          target = public_send(item)
          expect(allowed?(public_send(role), :update?, item: target)).to be(expected)
          expect(allowed?(public_send(role), :update?, item: target, status: target.status)).to be(expected)
        end
      end
    end
  end

  describe "update? changing the status (publish / unpublish)" do
    {
      coach_draft: { owner: true, coach: true, other_coach: false, assistant: false, outsider: false },
      coach_published: { owner: true, coach: true, other_coach: false, assistant: false, outsider: false },
      orphan_draft: { owner: true, coach: false, other_coach: false, assistant: false, outsider: false },
      global_published: { owner: false, coach: false, other_coach: false, assistant: false, outsider: false }
    }.each do |item, by_role|
      by_role.each do |role, expected|
        it "#{role} on #{item} → #{expected}" do
          target = public_send(item)
          new_status = target.status == "draft" ? "published" : "draft"
          expect(allowed?(public_send(role), :update?, item: target, status: new_status)).to be(expected)
        end
      end
    end
  end

  describe "destroy?" do
    {
      coach_draft: { owner: true, coach: true, other_coach: false, assistant: false, outsider: false },
      coach_published: { owner: true, coach: true, other_coach: false, assistant: false, outsider: false },
      orphan_draft: { owner: true, coach: false, other_coach: false, assistant: false, outsider: false },
      global_published: { owner: false, coach: false, other_coach: false, assistant: false, outsider: false }
    }.each do |item, by_role|
      by_role.each do |role, expected|
        it "#{role} on #{item} → #{expected}" do
          expect(allowed?(public_send(role), :destroy?, item: public_send(item))).to be(expected)
        end
      end
    end
  end

  describe "duplicate?" do
    {
      owner: true, coach: true, other_coach: true, assistant: true, outsider: false
    }.each do |role, expected|
      it "#{role} → #{expected} for a global item and an organization item" do
        expect(allowed?(public_send(role), :duplicate?, item: global_published)).to be(expected)
        expect(allowed?(public_send(role), :duplicate?, item: coach_published)).to be(expected)
      end
    end
  end
end
