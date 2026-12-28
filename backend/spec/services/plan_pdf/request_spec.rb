# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdf::Request do
  def parse(from: "2026-12-14", to: "2026-12-20", include: "all", **options)
    described_class.parse!(from: from, to: to, include: include, max_days: 7, **options)
  end

  def code_of(**)
    parse(**)
    nil
  rescue PlanPdf::Error => e
    expect(e.message).to eq(I18n.t("plan_pdf.errors.#{e.code}", max_days: 7))
    e.code
  end

  it "parses dates and what to include" do
    request = parse(include: "training")

    expect(request).to have_attributes(from: Date.new(2026, 12, 14), to: Date.new(2026, 12, 20), include: "training", days: 7,
                                       training?: true, nutrition?: false)
    expect(parse(include: nil)).to have_attributes(include: "all", training?: true, nutrition?: true)
  end

  it "defaults to the week of `today`, and to a week from `from`" do
    today = Date.new(2026, 12, 18)

    expect(parse(from: nil, to: "", today: today)).to have_attributes(from: Date.new(2026, 12, 14), to: Date.new(2026, 12, 20))
    expect(parse(from: "2026-12-16", to: nil, today: today).to).to eq(Date.new(2026, 12, 22))
  end

  it "requires both dates without `today`" do
    expect(code_of(from: nil)).to eq("invalid_dates")
    expect(code_of(to: "")).to eq("invalid_dates")
  end

  it "refuses anything that is not an ISO date" do
    [ "14/12/2026", "2026-02-30", "2026-12-14\0", "2026-12-14\n", "20261214", "0000-01-01", "9999-12-31", [ "2026-12-14" ], { "a" => "b" }, 5 ]
      .each { |value| expect(code_of(from: value, today: Date.new(2026, 12, 18))).to eq("invalid_dates"), value.inspect }
  end

  it "refuses an inverted or too long range and an unknown include" do
    expect(code_of(to: "2026-12-13")).to eq("to_before_from")
    expect(code_of(to: "2026-12-21")).to eq("range_too_long")
    [ "diet", [ "all" ], { "all" => "1" }, "all\0" ].each { |value| expect(code_of(include: value)).to eq("invalid_include") }
  end
end
