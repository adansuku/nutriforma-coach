# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: block tree loading, ancestry and the plan sessions in reach.
RSpec.describe "Blocks queries" do
  let(:organization) { create(:organization) }

  def slot(parent, child, day_offset, position = 0)
    create(:block_slot, parent_block: parent, child_block: child, day_offset: day_offset, position: position)
  end

  describe Blocks::TreeQuery do
    it "loads the whole tree, slots in day and position order, a shared child under each parent" do
      run = create(:block, organization: organization)
      strength = create(:block, organization: organization)
      week = create(:block, :week, organization: organization)
      slot(week, run, 2)
      slot(week, strength, 0, 1)
      slot(week, run, 0, 0)
      program = create(:block, :program, organization: organization)
      slot(program, week, 7)
      slot(program, week, 0)

      tree = described_class.call(program)

      expect(tree).to have_attributes(id: program.id, kind: "training_program")
      expect(tree.slots.map(&:day_offset)).to eq([ 0, 7 ])
      expect(tree.slots.first.child.slots.map { |s| [ s.day_offset, s.position, s.child.id ] })
        .to eq([ [ 0, 0, run.id ], [ 0, 1, strength.id ], [ 2, 0, run.id ] ])
      expect(tree.slots.last.child.slots.size).to eq(3)
      expect(Blocks::Schedule.new(tree).entries.size).to eq(6)
    end

    it "stops loading past the depth cap, so a cycle in bad data still ends as TooDeep" do
      first = create(:block, :program, organization: organization)
      second = create(:block, :program, organization: organization)
      slot(first, second, 0)
      BlockSlot.insert_all!([ { parent_block_id: second.id, child_block_id: first.id, day_offset: 0, position: 0 } ])

      tree = described_class.call(first)
      expect { Blocks::Schedule.new(tree).depth }.to raise_error(Blocks::Schedule::TooDeep)
    end

    # NUTRI-114: roots that are also inside other roots are loaded once.
    it "loads several blocks at once, each with the tree it has alone" do
      week = create(:block, :week, organization: organization)
      slot(week, create(:block, organization: organization), 2)
      inner = create(:block, :program, organization: organization)
      slot(inner, week, 0)
      outer = create(:block, :program, organization: organization)
      slot(outer, inner, 0)
      slot(outer, week, 7)
      empty = create(:block, :program, organization: organization)
      blocks = [ week, outer, empty, inner ]

      expect(described_class.all(blocks)).to eq(blocks.to_h { |block| [ block.id, described_class.call(block) ] })
      expect(described_class.all([])).to eq({})
    end

    it "keeps a broken tree from breaking the others of the batch" do
      looped = create(:block, :program, organization: organization)
      BlockSlot.insert_all!([ { parent_block_id: looped.id, child_block_id: looped.id, day_offset: 0, position: 0 } ])
      week = create(:block, :week, organization: organization)
      program = create(:block, :program, organization: organization)
      slot(program, week, 7)

      trees = described_class.all([ looped, program ])

      expect { Blocks::Schedule.new(trees[looped.id]).length_days }.to raise_error(Blocks::Schedule::TooDeep)
      expect(Blocks::Schedule.new(trees[program.id]).length_days).to eq(14)
    end
  end

  describe Blocks::AncestryQuery do
    it "returns every ancestor and the longest chain above" do
      week = create(:block, :week, organization: organization)
      inner = create(:block, :program, organization: organization)
      outer = create(:block, :program, organization: organization)
      other = create(:block, :program, organization: organization)
      slot(inner, week, 0)
      slot(outer, inner, 0)
      slot(other, week, 0)

      ancestry = described_class.new(week.id)
      expect(ancestry.ids).to eq(Set[inner.id, outer.id, other.id])
      expect(ancestry.levels).to eq(2)
      expect(described_class.new(outer.id).levels).to eq(0)
    end
  end

  describe Blocks::SessionsInReachQuery do
    let(:owner) { member("owner") }
    let(:coach) { member("coach") }
    let(:other_coach) { member("coach") }
    let(:assistant) { member("assistant") }

    def member(role)
      create(:membership, organization: organization, role: role).user
    end

    def client_session(coach:, status: :active, organization: self.organization)
      link = create(:coach_client, status, organization: organization, coach: coach)
      link.update!(client: create(:user)) if link.client.nil?
      create(:session, training_plan: create(:training_plan, user: link.client)).tap { |s| s.define_singleton_method(:link) { link } }
    end

    def reach(user)
      described_class.call(user: user, organization: organization).pluck(:id)
    end

    it "applies the view_clients reach of each role, active and archived links alike" do
      own = client_session(coach: coach)
      archived = client_session(coach: coach, status: :archived)
      others = client_session(coach: other_coach)
      create(:coach_client_assistant, coach_client: others.link, assistant: assistant)

      expect(reach(owner)).to contain_exactly(own.id, archived.id, others.id)
      expect(reach(coach)).to contain_exactly(own.id, archived.id)
      expect(reach(assistant)).to contain_exactly(others.id)
    end

    it "excludes invited links, other organizations and non-members" do
      invited = client_session(coach: coach, status: :with_email)
      foreign_coach = create(:membership, role: "owner").user
      foreign = client_session(coach: foreign_coach, organization: foreign_coach.organizations.first)
      outsider = create(:user, :coach)

      expect(reach(owner)).not_to include(invited.id, foreign.id)
      expect(reach(foreign_coach)).to be_empty
      expect(reach(outsider)).to be_empty
    end
  end
end
