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

# NUTRI-046: blocks reuse the same cells (Block quacks `global?` and
# `published?`); every role × the main actions on a block.
RSpec.describe LibraryItemPolicy, "with blocks" do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:outsider) { create(:user, :coach) }

  let(:coach_draft) { create(:block, organization: organization, created_by: coach) }
  let(:coach_published) { create(:block, :published, organization: organization, created_by: coach) }
  let(:foreign_block) { create(:block, organization: create(:organization)) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def allowed?(user, action, item: nil, status: nil)
    context = LibraryItemPolicy::Context.new(organization: organization, item: item, status: status)
    described_class.new(user, context).public_send(action)
  end

  {
    owner: { show: true, edit_draft: true, edit_published: true, publish: true, destroy: true, duplicate: true },
    coach: { show: true, edit_draft: true, edit_published: true, publish: true, destroy: true, duplicate: true },
    other_coach: { show: true, edit_draft: true, edit_published: true, publish: false, destroy: false, duplicate: true },
    assistant: { show: true, edit_draft: true, edit_published: false, publish: false, destroy: false, duplicate: true },
    outsider: { show: false, edit_draft: false, edit_published: false, publish: false, destroy: false, duplicate: false }
  }.each do |role, expected|
    it "#{role}: #{expected}" do
      user = public_send(role)

      expect(allowed?(user, :show?, item: coach_draft)).to be(expected[:show])
      expect(allowed?(user, :update?, item: coach_draft)).to be(expected[:edit_draft])
      expect(allowed?(user, :update?, item: coach_published)).to be(expected[:edit_published])
      expect(allowed?(user, :update?, item: coach_draft, status: "published")).to be(expected[:publish])
      expect(allowed?(user, :destroy?, item: coach_draft)).to be(expected[:destroy])
      expect(allowed?(user, :duplicate?, item: coach_published)).to be(expected[:duplicate])
    end
  end

  it "lets an assistant create a draft block but not a published one" do
    expect(allowed?(assistant, :create?, status: "draft")).to be(true)
    expect(allowed?(assistant, :create?, status: "published")).to be(false)
  end

  # NUTRI-114: a global template is read-only for every role, duplicable.
  %i[owner coach assistant].each do |role|
    it "#{role}: shows and duplicates a global template, never edits, publishes or deletes it" do
      user = public_send(role)
      template = create(:block, :global)

      expect(allowed?(user, :show?, item: template)).to be(true)
      expect(allowed?(user, :duplicate?, item: template)).to be(true)
      expect(allowed?(user, :update?, item: template)).to be(false)
      expect(allowed?(user, :update?, item: template, status: "draft")).to be(false)
      expect(allowed?(user, :destroy?, item: template)).to be(false)
    end
  end

  it "keeps a global template from outsiders, and a global draft from everyone" do
    expect(allowed?(outsider, :show?, item: create(:block, :global))).to be(false)
    expect(allowed?(outsider, :duplicate?, item: create(:block, :global))).to be(false)
    expect(allowed?(owner, :show?, item: create(:block, :global, status: "draft"))).to be(false)
    expect(allowed?(owner, :duplicate?, item: create(:block, :global, status: "draft"))).to be(false)
  end

  it "denies another organization's block even to the owner" do
    expect(allowed?(owner, :show?, item: foreign_block)).to be(false)
    expect(allowed?(owner, :duplicate?, item: foreign_block)).to be(false)
  end
end
