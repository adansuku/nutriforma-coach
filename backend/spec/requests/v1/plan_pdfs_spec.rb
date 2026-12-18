# frozen_string_literal: true

require "rails_helper"

RSpec.describe "GET /v1/plans/pdf", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:monday) { Date.new(2026, 12, 14) }

  before do
    travel_to(Time.utc(2026, 12, 18, 10))
    create(:session, training_plan: create(:training_plan, user: user, starts_on: monday), name: "Mi sesión")
    create(:meal, nutrition_plan: create(:nutrition_plan, user: user, starts_on: monday), recipe: create(:recipe, name: "Mi receta"))
  end

  def get_pdf(headers: {}, **params)
    get "/v1/plans/pdf", params: params, headers: auth_header_for(user).merge(headers)
  end

  def expect_error(code, **)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body).to eq("error" => I18n.t("plan_pdf.errors.#{code}", **))
  end

  it "serves the current week by default, inline" do
    get_pdf

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/pdf")
    expect(response.headers["Content-Disposition"]).to start_with('inline; filename="plan-2026-12-14.pdf"')
    expect(pdf_text(response.body)).to include("14 – 20 de diciembre de 2026", "Mi sesión", "Mi receta")
  end

  it "takes the current week in the request's time zone" do
    travel_to(Time.utc(2026, 12, 20, 23, 30)) # already Monday 21 in Madrid, still Sunday in New York

    get_pdf(headers: { "X-Time-Zone" => "America/New_York" })
    expect(response.headers["Content-Disposition"]).to include("plan-2026-12-14.pdf")

    get_pdf(headers: { "X-Time-Zone" => "Europe/Madrid" })
    expect_error("nothing_planned")
  end

  it "turns the week at the athlete's own midnight" do
    create(:session, training_plan: create(:training_plan, user: user, starts_on: monday + 7, week: 2), name: "Semana nueva")
    madrid = { "X-Time-Zone" => "Europe/Madrid" }

    travel_to(Time.utc(2026, 12, 20, 22, 59, 59))
    get_pdf(headers: madrid)
    expect(pdf_text(response.body)).to include("Mi sesión", "Generado el 20 de diciembre de 2026")

    travel_to(Time.utc(2026, 12, 20, 23))
    get_pdf(headers: madrid)
    expect(pdf_text(response.body)).to include("Semana nueva", "21 – 27 de diciembre de 2026", "Generado el 21 de diciembre de 2026")
  end

  it "prints the dates and the part asked for" do
    get_pdf(from: "2026-12-14", to: "2026-12-14", include: "training")

    expect(pdf_text(response.body)).to include("Mi sesión").and(satisfy { |text| text.exclude?("Mi receta") })
  end

  it "never prints another user's plan" do
    other = create(:user)
    create(:session, training_plan: create(:training_plan, user: other, starts_on: monday), name: "Ajena")

    get_pdf(user_id: other.id)

    expect(pdf_text(response.body)).not_to include("Ajena")
  end

  it "needs a JWT" do
    get "/v1/plans/pdf"

    expect(response).to have_http_status(:unauthorized)
  end

  it "answers 422 with a message to a range it can't print" do
    get_pdf(from: "2026-12-14", to: "2026-12-21")
    expect_error("range_too_long", max_days: 7)
    get_pdf(from: "2026-12-14", to: "2026-12-13")
    expect_error("to_before_from")
    get_pdf(from: "2027-12-14")
    expect_error("nothing_planned")
    get_pdf(include: "diet")
    expect_error("invalid_include")
  end

  it "answers 422, never 500, to malformed parameters" do
    [ "nope", "2026-13-40", "2026-12-14\0", [ "2026-12-14" ], { a: "b" } ].each do |value|
      get_pdf(from: value)
      expect_error("invalid_dates")
      get_pdf(to: value)
      expect_error("invalid_dates")
    end
    [ [ "all" ], { all: "1" }, "all\0" ].each do |value|
      get_pdf(include: value)
      expect_error("invalid_include")
    end
  end
end
