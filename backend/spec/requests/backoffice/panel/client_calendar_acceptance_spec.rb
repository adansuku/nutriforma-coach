# frozen_string_literal: true

require "rails_helper"

# NUTRI-053 acceptance: «planificar 4 semanas de entreno y dieta a un
# cliente nuevo con bloques guardados en < 3 min». With saved blocks (a
# 4-week training program and a nutrition week), a coach plans a new client
# with at most 4 write requests (preview + confirm of each) and the week
# and month pages show the 28 days.
RSpec.describe "Coach panel: planning a new client's 4 weeks from saved blocks", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:client) { create(:user, name: "Javier Torres") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:base) { "/admin/panel/clients/#{link.id}/calendar" }
  let(:start) { Date.new(2027, 1, 4) }
  let(:days) { (start..(start + 27)).to_a }

  let(:program) do
    easy = session_block(organization, name: "Rodaje suave")
    strength = session_block(organization, name: "Fuerza")
    long = session_block(organization, name: "Tirada larga")
    week = training_week(organization, { 0 => easy, 2 => strength, 5 => long }, name: "Semana base")
    training_program(organization, [ week, week, week, week ], name: "Programa 4 semanas", status: "published")
  end
  let(:nutrition_week) do
    day = recipe_block(organization, "nutrition_day", [
      { recipe: create(:recipe, name: "Avena con fruta"), meal_type: "breakfast" },
      { recipe: create(:recipe, name: "Arroz con pollo"), meal_type: "lunch" },
      { recipe: create(:recipe, name: "Crema de verduras"), meal_type: "dinner" }
    ], name: "Día tipo")
    composite_block(organization, "nutrition_week", (0..6).to_h { |offset| [ offset, day ] }, name: "Semana tipo 2 200")
  end

  around { |example| travel_to(Time.zone.local(2026, 12, 30, 9)) { example.run } }

  def page
    Nokogiri::HTML(response.body)
  end

  def dates_with(model, plan)
    model.joins(plan).where(plan.to_s.pluralize => { user_id: client.id })
         .distinct.pluck(Arel.sql("#{plan.to_s.pluralize}.starts_on + (#{model.table_name}.day - 1)")).sort
  end

  it "plans 4 weeks of training and diet with 2 previews and 2 confirms" do
    program
    nutrition_week
    sign_in_coach(coach)
    expect(TrainingPlan.where(user_id: client.id).count + NutritionPlan.where(user_id: client.id).count).to eq(0)

    writes = 0
    apply = lambda do |params|
      post "#{base}/apply", params: params
      writes += 1
      response
    end

    training = { block_id: program.id, starts_on: start.iso8601, range: "once", mode: "replace" }
    expect(apply.call(training)).to have_http_status(:ok)
    expect(page.css("#calendar-preview-counts li").first.text.squish).to eq("12 sesiones")
    expect(page.at_css("#calendar-preview-no-conflicts")).to be_present
    expect(apply.call(training.merge(confirm: "1"))).to have_http_status(:see_other)

    diet = { block_id: nutrition_week.id, starts_on: start.iso8601, range: "until", until: (start + 27).iso8601,
             mode: "replace", filter: "nutrition" }
    expect(apply.call(diet)).to have_http_status(:ok)
    expect(page.css("#calendar-preview-counts li")[1].text.squish).to eq("84 comidas")
    expect(apply.call(diet.merge(confirm: "1"))).to have_http_status(:see_other)

    expect(writes).to eq(4)
    expect(dates_with(Session, :training_plan).size).to eq(12)
    expect(dates_with(Session, :training_plan).minmax).to eq([ start, start + 26 ])
    expect(dates_with(Meal, :nutrition_plan)).to eq(days)

    get base, params: { date: (start + 7).iso8601 }
    expect(page.css("li[data-item-type=session]").size).to eq(3)
    expect(page.css("li[data-item-type=meal]").size).to eq(21)

    get base, params: { view: "month", date: "2027-01-15" }
    days.each do |date|
      cell = page.at_css("#calendar-day-#{date.iso8601}")
      expect(cell.text).to include("3 comidas"), date.iso8601
    end
    expect(page.css(".calendar-month-session").map(&:text).tally)
      .to eq("Rodaje suave" => 4, "Fuerza" => 4, "Tirada larga" => 4)
  end
end
