# frozen_string_literal: true

require "rails_helper"

# BlocksQuery's `origin` filter (NUTRI-114): the organization's own blocks by
# default, the published templates of Nutriforma, or both.
RSpec.describe BlocksQuery do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }

  before do
    create(:block, organization: organization, name: "Own", created_by: coach, sport: "padel")
    create(:block, :global, name: "Template", sport: "padel")
    create(:block, :global, name: "Boxing template", sport: "boxing")
    create(:block, :global, name: "Retired", status: "draft", sport: "padel")
    create(:block, :published, name: "Foreign", sport: "padel")
  end

  def names(**filters)
    described_class.new(organization: organization, user: coach).call(filters).map(&:name)
  end

  it "lists only the organization's blocks by default, so existing callers don't change" do
    expect(names).to eq([ "Own" ])
    expect(names(origin: "")).to eq([ "Own" ])
    expect(names(origin: "organization")).to eq([ "Own" ])
  end

  it "lists the published global templates, or both" do
    expect(names(origin: "global")).to eq([ "Boxing template", "Template" ])
    expect(names(origin: "all")).to eq([ "Boxing template", "Own", "Template" ])
  end

  it "combines with the other filters" do
    expect(names(origin: "global", sport: "padel")).to eq([ "Template" ])
    expect(names(origin: "global", q: "boxing")).to eq([ "Boxing template" ])
    expect(names(origin: "global", status: "draft")).to be_empty
    expect(names(origin: "all", mine: "true")).to eq([ "Own" ])
  end

  # NUTRI-115
  it "lists the strength templates for gym, not the gym blocks for strength, and nothing for an unknown sport" do
    create(:block, :global, name: "Strength template", sport: "strength")
    create(:block, organization: organization, name: "Own gym", created_by: coach, sport: "gym")

    expect(names(origin: "global", sport: "gym")).to eq([ "Strength template" ])
    expect(names(origin: "all", sport: "gym")).to eq([ "Own gym", "Strength template" ])
    expect(names(origin: "all", sport: "strength")).to eq([ "Strength template" ])
    expect(names(origin: "all", sport: "quidditch")).to be_empty
  end

  it "matches nothing with an unknown origin" do
    expect(names(origin: "staff")).to be_empty
  end
end
