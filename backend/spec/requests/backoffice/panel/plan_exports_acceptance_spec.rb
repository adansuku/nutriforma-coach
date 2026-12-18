# frozen_string_literal: true

require "rails_helper"

# NUTRI-039 acceptance: «exportar 4 semanas de entreno + dieta de un cliente
# de gym, uno de pádel y uno de trail: PDF legible con las métricas propias de
# cada deporte». The whole way: saved blocks laid on the calendar, the panel's
# form, the job, the card and the text of the file downloaded.
RSpec.describe "Coach panel: exporting 4 weeks of training and diet per sport", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper
  include CalendarHelpers

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:coach) { create(:membership, organization: organization, user: create(:user, :coach, name: "Pablo Gil")).user }
  let(:monday) { Date.new(2026, 12, 14) }

  around { |example| travel_to(Time.zone.local(2026, 12, 18, 10)) { example.run } }

  def page
    Nokogiri::HTML(response.body)
  end

  def new_client(name, sport)
    client = create(:user, name: name)
    create(:profile, user: client, sport: sport)
    create(:coach_client, :active, organization: organization, coach: coach, client: client)
  end

  # The same session every Tuesday and the same lunch every day, for 4 weeks.
  def plan_four_weeks(link, session:, exercise:, dish:, **prescription)
    block = create(:block, organization: organization, name: session, sport: link.client.profile.sport)
    create(:block_exercise, block: block, exercise: create(:exercise, name: exercise), sets: nil, reps: nil, **prescription)
    week = training_week(organization, { 1 => block })
    apply(link, training_program(organization, [ week ] * 4))

    recipe = create(:recipe, name: dish)
    create(:recipe_food, recipe: recipe, food: create(:food, name: "Base de #{dish}"), quantity_g: 100)
    day = recipe_block(organization, "nutrition_day", [ { recipe: recipe, meal_type: "lunch" } ])
    diet = composite_block(organization, "nutrition_week", (0..6).index_with { day })
    4.times { |index| apply(link, diet, starts_on: monday + (index * 7)) }
  end

  def apply(link, block, starts_on: monday)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, performed_by: coach, block: block, starts_on: starts_on).call
  end

  # What the coach does → the text of the file they open.
  def exported_text(link)
    post "/admin/panel/clients/#{link.id}/plan_exports", params: { period: "four_weeks", include: "all" }
    expect(link.plan_exports.sole).to have_attributes(status: "queued", starts_on: monday, ends_on: monday + 27)
    perform_enqueued_jobs(only: PlanExportJob)

    get response.location
    get page.at_css("a#plan-export-open")["href"]
    expect(response.media_type).to eq("application/pdf")
    pdf_text(response.body)
  end

  it "prints each client's own plan with the metrics of their sport" do
    gym = new_client("Gema Gym", "strength")
    padel = new_client("Pepa Pádel", "padel")
    trail = new_client("Teo Trail", "trail")
    plan_four_weeks(gym, session: "Fuerza pesada", exercise: "Sentadilla", dish: "Arroz con pollo",
                         sets: 5, reps: "4-6", rest_seconds: 180, metrics: { "weight_kg" => 82.5, "rir" => 2 })
    plan_four_weeks(padel, session: "Bandeja y víbora", exercise: "Pared", dish: "Lentejas",
                           rounds: 6, duration_seconds: 240, rest_seconds: 60)
    plan_four_weeks(trail, session: "Cuestas largas", exercise: "Subida", dish: "Pasta",
                           distance_m: 12_000, metrics: { "elevation_gain_m" => 650 })
    sign_in_coach(coach)

    expected = {
      gym => [ "Gema Gym", "Fuerza pesada", "Sentadilla", "5 × 4-6", "Peso (kg): 82,5", "RIR: 2", "Arroz con pollo" ],
      padel => [ "Pepa Pádel", "Bandeja y víbora", "Pared", "Asaltos / rondas: 6", "Duración (min): 4", "Lentejas" ],
      trail => [ "Teo Trail", "Cuestas largas", "Subida", "Distancia (m): 12000", "Desnivel (m): 650", "Pasta" ]
    }
    texts = expected.keys.index_with { |link| exported_text(link) }

    expected.each do |link, own|
      others = (expected.values - [ own ]).flatten
      expect(texts[link]).to include("Club Norte", "Pablo Gil", "14 de diciembre de 2026 – 10 de enero de 2027", *own)
      others.each { |text| expect(texts[link]).not_to include(text) }
      # 4 weeks of it: a session a week, a lunch a day and a shopping list a week.
      expect(texts[link].scan("#{own[1]} ").size).to eq(4)
      expect(texts[link].scan("Total del día").size).to eq(28)
      expect(texts[link].scan(/Semana [1-4] · /).tally.values).to eq([ 2, 2, 2, 2 ])
      expect(texts[link].scan("700 g").size).to eq(4)
    end
  end
end
