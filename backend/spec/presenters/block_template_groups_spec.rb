# frozen_string_literal: true

require "rails_helper"

RSpec.describe BlockTemplateGroups do
  subject(:groups) { described_class.new(blocks) }

  let(:blocks) do
    [ block("a", "nutrition_day"), block("b", "training_week", "padel"), block("c", "training_session", nil),
      block("d", "training_session", "retired_sport"), block("e", "training_session", "padel"),
      block("f", "training_session", "trail"), block("g", "training_session", "padel"), block("h", "meal") ]
  end

  def block(name, kind, sport = nil)
    Block.new(name: name, kind: kind, sport: sport)
  end

  it "groups by sport in its order: sports, unknown sports, no sport, the diet" do
    expect(groups.by_sport.map { |group, list| [ group, list.map(&:name) ] })
      .to eq([ [ "trail", %w[f] ], [ "padel", %w[e g b] ], [ "retired_sport", %w[d] ], [ nil, %w[c] ], [ :nutrition, %w[h a] ] ])
  end

  it "groups by kind, each in the order of the sports" do
    expect(groups.by_kind.transform_values { |list| list.map(&:name) })
      .to eq("training_session" => %w[f e g d c], "training_week" => %w[b], "nutrition_day" => %w[a], "meal" => %w[h])
  end

  it "is empty without templates" do
    expect(described_class.new([])).to have_attributes(by_sport: [], by_kind: {})
  end
end
