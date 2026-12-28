# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: the log of calendar operations (undo stack).
RSpec.describe CalendarOperation do
  let(:organization) { create(:organization) }
  let(:client) { create(:user) }

  def operation(**attributes)
    described_class.create!(organization: organization, client: client, kind: "apply", **attributes)
  end

  it "is valid with an organization, a client and a known kind" do
    expect(operation).to be_persisted
    expect(operation.payload).to eq({})
  end

  it "rejects an unknown kind or mode" do
    expect(described_class.new(organization: organization, client: client, kind: "erase")).not_to be_valid
    expect(described_class.new(organization: organization, client: client, kind: "apply", mode: "merge")).not_to be_valid
  end

  it "accepts every kind and no mode (a move has none)" do
    described_class::KINDS.each do |kind|
      expect(described_class.new(organization: organization, client: client, kind: kind)).to be_valid
    end
  end

  it "rejects a payload that is not an object" do
    expect(described_class.new(organization: organization, client: client, kind: "copy", payload: [ 1 ])).not_to be_valid
  end

  it "lists not undone operations, latest first" do
    first = operation(created_at: 2.minutes.ago)
    second = operation(created_at: 1.minute.ago)
    operation(undone_at: Time.current)

    expect(described_class.not_undone.latest_first.to_a).to eq([ second, first ])
  end

  it "is reapplicable only for an apply or reapply that is not undone" do
    expect(operation.reapplicable?).to be(true)
    expect(operation(kind: "reapply").reapplicable?).to be(true)
    expect(operation(kind: "copy").reapplicable?).to be(false)
    expect(operation(undone_at: Time.current).reapplicable?).to be(false)
  end

  # Review regression: reapplying an apply that was already reapplied added
  # the block a second time. Only the latest link of the chain qualifies.
  it "is not reapplicable while a not-undone reapply points at it, preloaded or not" do
    source = operation
    reapply = operation(kind: "reapply", reapplied_from: source)

    expect(source.reload.reapplicable?).to be(false)
    expect(reapply.reapplicable?).to be(true)
    expect(described_class.includes(:reapplies).find(source.id).reapplicable?).to be(false)

    reapply.update!(undone_at: Time.current)

    expect(source.reload.reapplicable?).to be(true)
    expect(described_class.includes(:reapplies).find(source.id).reapplicable?).to be(true)
  end

  it "keeps the operation when its block, coach or source operation is deleted (FK nullify)" do
    coach = create(:user, :coach)
    block = create(:block, organization: organization)
    source = operation
    reapply = operation(kind: "reapply", block: block, performed_by: coach, reapplied_from: source)

    block.destroy!
    coach.destroy!
    source.delete

    expect(reapply.reload.slice(:block_id, :performed_by_id, :reapplied_from_id).values).to eq([ nil, nil, nil ])
  end

  it "goes away with the client's account" do
    operation

    expect { client.destroy! }.to change(described_class, :count).by(-1)
  end
end
