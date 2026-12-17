# frozen_string_literal: true

require "rails_helper"

RSpec.describe BlockSlot, type: :model do
  let(:organization) { create(:organization) }
  let(:session) { create(:block, organization: organization) }
  let(:week) { create(:block, :week, organization: organization) }
  let(:program) { create(:block, :program, organization: organization) }

  def slot(parent, child, day_offset = 0)
    build(:block_slot, parent_block: parent, child_block: child, day_offset: day_offset)
  end

  it "lets a week hold sessions on days 0..6" do
    expect(slot(week, session, 0)).to be_valid
    expect(slot(week, session, 6)).to be_valid
  end

  it "rejects a day outside the week" do
    row = slot(week, session, 9)

    expect(row).not_to be_valid
    expect(row.errors.details[:day_offset]).to include(error: :outside_week)
    expect(slot(week, session, -1)).not_to be_valid
  end

  it "rejects a week or a program inside a week" do
    row = slot(week, create(:block, :week, organization: organization))

    expect(row).not_to be_valid
    expect(row.errors[:child_block].join).to include(I18n.t("blocks.kinds.training_week"))
    expect(slot(week, program)).not_to be_valid
  end

  it "lets a program hold weeks and programs on week boundaries" do
    expect(slot(program, week, 0)).to be_valid
    expect(slot(program, week, 21)).to be_valid
    expect(slot(program, create(:block, :program, organization: organization), 7)).to be_valid
  end

  it "rejects a program day that is not a week start" do
    row = slot(program, week, 3)

    expect(row).not_to be_valid
    expect(row.errors.details[:day_offset]).to include(error: :not_week_start)
  end

  it "rejects a session directly inside a program" do
    expect(slot(program, session, 0)).not_to be_valid
  end

  it "rejects slots on a session block" do
    row = slot(session, create(:block, organization: organization))

    expect(row).not_to be_valid
    expect(row.errors.details[:parent_block]).to include(error: :not_composite)
  end

  it "rejects the block itself as a child" do
    row = slot(program, program, 0)

    expect(row).not_to be_valid
    expect(row.errors.details[:child_block]).to include(error: :itself)
  end

  it "rejects a child of another organization" do
    row = slot(week, create(:block))

    expect(row).not_to be_valid
    expect(row.errors.details[:child_block]).to include(error: :other_organization)
  end

  describe "nutrition week (NUTRI-047)" do
    let(:nutrition_week) { create(:block, :nutrition_week, organization: organization) }
    let(:nutrition_day) { create(:block, :nutrition_day, organization: organization) }

    it "holds nutrition days on days 0..6" do
      expect(slot(nutrition_week, nutrition_day, 0)).to be_valid
      expect(slot(nutrition_week, nutrition_day, 6)).to be_valid
      expect(slot(nutrition_week, nutrition_day, 7).tap(&:validate).errors.details[:day_offset])
        .to include(error: :outside_week)
    end

    it "takes at most one day per day_offset" do
      create(:block_slot, parent_block: nutrition_week, child_block: nutrition_day, day_offset: 3)
      row = slot(nutrition_week, create(:block, :nutrition_day, organization: organization), 3)

      expect(row).not_to be_valid
      expect(row.errors.details[:day_offset]).to include(error: :day_taken)
      expect(slot(nutrition_week, nutrition_day, 4)).to be_valid
    end

    it "rejects a meal, a training session or a week inside it" do
      [ create(:block, :meal, organization: organization), session, week,
        create(:block, :nutrition_week, organization: organization) ].each do |child|
        row = slot(nutrition_week, child)

        expect(row).not_to be_valid
        expect(row.errors.details[:child_block]).to include(a_hash_including(error: :wrong_kind))
      end
    end

    it "rejects a nutrition day inside a training week or a program" do
      expect(slot(week, nutrition_day)).not_to be_valid
      expect(slot(program, nutrition_week)).not_to be_valid
    end

    it "rejects slots on a meal or a nutrition day" do
      [ create(:block, :meal, organization: organization), nutrition_day ].each do |leaf|
        row = slot(leaf, create(:block, :nutrition_day, organization: organization))

        expect(row).not_to be_valid
        expect(row.errors.details[:parent_block]).to include(error: :not_composite)
      end
    end
  end
end
