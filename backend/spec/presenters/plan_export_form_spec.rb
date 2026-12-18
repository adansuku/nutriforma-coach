# frozen_string_literal: true

require "rails_helper"

# NUTRI-039: the «Exportar PDF» dialog resolves its presets on the server and
# preselects the one that matches the dates it opens with.
RSpec.describe PlanExportForm do
  let(:today) { Date.new(2026, 12, 18) } # a Friday
  let(:this_week) { [ Date.new(2026, 12, 14), Date.new(2026, 12, 20) ] }

  def form(params = {}, shown: this_week, include: "all")
    described_class.new(ActionController::Parameters.new(params), shown: shown, include: include, today: today)
  end

  it "resolves the presets from this Monday, whatever dates come with them" do
    typed = { from: "2025-01-01", to: "nonsense" }

    expect(form(typed.merge(period: "week")).dates).to eq(this_week)
    expect(form(typed.merge(period: "four_weeks")).dates).to eq([ Date.new(2026, 12, 14), Date.new(2027, 1, 10) ])
    expect(form(typed.merge(period: "custom")).dates).to eq([ "2025-01-01", "nonsense" ])
  end

  it "opens with the range and content on screen" do
    expect(form(shown: this_week, include: "nutrition")).to have_attributes(period: "week", include: "nutrition")
    expect(form(shown: [ Date.new(2026, 12, 21), Date.new(2026, 12, 27) ]))
      .to have_attributes(period: "custom", from: "2026-12-21", to: "2026-12-27")
  end

  it "recognises the preset of a retry link" do
    expect(form({ from: "2026-12-14", to: "2027-01-10", include: "training" }))
      .to have_attributes(period: "four_weeks", include: "training")
  end

  it "keeps what was sent, a blank date included, so it is refused instead of replaced" do
    expect(form({ period: "custom", from: "", to: "2026-12-20", include: "bogus" }))
      .to have_attributes(dates: [ "", "2026-12-20" ], include: "bogus")
    expect(form({ period: "bogus", from: [ "x" ], to: { a: 1 } }).period).to eq("custom")
  end
end
