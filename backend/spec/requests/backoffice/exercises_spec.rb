# frozen_string_literal: true

require "rails_helper"

# NUTRI-049: the exercise backoffice reads sports from the catalog.
RSpec.describe "Backoffice exercises — sports", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "operator") }

  before { sign_in admin, scope: :admin }

  it "offers every active sport in the form, with i18n names, plus the technique type" do
    get "/admin/exercises/new"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('value="boxing"', "Boxeo", 'value="padel"', "Pádel")
    expect(response.body).to include('value="technique"')
    expect(response.body).to include("Asaltos / rondas")
  end

  it "creates a boxing exercise with metrics (blank checkbox value stripped)" do
    expect do
      post "/admin/exercises", params: { exercise: {
        name: "Saco 1-2-3", type: "technique", sport: "boxing", status: "published",
        metrics: [ "", "rounds", "work_seconds", "rest_seconds" ]
      } }
    end.to change(Exercise, :count).by(1)

    expect(Exercise.find_by!(name: "Saco 1-2-3").metrics).to eq(%w[rounds work_seconds rest_seconds])
  end

  it "shows the instructions field and saves it" do
    get "/admin/exercises/new"
    expect(response.body).to include('name="exercise[instructions]"', "Un paso por línea.")

    post "/admin/exercises", params: { exercise: {
      name: "Remo", type: "strength", sport: "strength", status: "draft", instructions: "Pull\nRelease"
    } }

    expect(Exercise.find_by!(name: "Remo").instructions).to eq("Pull\nRelease")
  end

  it "rejects metrics that don't belong to the sport" do
    post "/admin/exercises", params: { exercise: {
      name: "Saco watts", type: "technique", sport: "boxing", status: "draft", metrics: %w[power_watts]
    } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(Exercise.exists?(name: "Saco watts")).to be false
  end

  it "clears metrics when every checkbox is unticked" do
    exercise = create(:exercise, sport: "boxing", metrics: %w[rounds])

    patch "/admin/exercises/#{exercise.id}", params: { exercise: { metrics: [ "" ] } }

    expect(exercise.reload.metrics).to eq([])
  end

  it "pre-ticks the saved metrics when editing" do
    exercise = create(:exercise, sport: "boxing", metrics: %w[rounds rest_seconds])

    get "/admin/exercises/#{exercise.id}/edit"

    checked = Nokogiri::HTML(response.body).css("input[name='exercise[metrics][]'][checked]").map { |i| i["value"] }
    expect(checked).to contain_exactly("rounds", "rest_seconds")
  end

  it "keeps a sport deactivated after saving selected when editing (regression)" do
    exercise = create(:exercise, sport: "swimming")
    Sport.find_by!(key: "swimming").update!(active: false)

    get "/admin/exercises/#{exercise.id}/edit"

    selected = Nokogiri::HTML(response.body).at_css("select[name='exercise[sport]'] option[selected]")
    expect(selected&.[]("value")).to eq("swimming")
  end

  it "rejects an unknown sport" do
    post "/admin/exercises", params: { exercise: { name: "Quidditch drill", sport: "quidditch", status: "draft" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(Exercise.exists?(name: "Quidditch drill")).to be false
  end

  it "ignores a filter that is not a catalog sport (lists everything)" do
    create(:exercise, name: "Saco 1-2-3", sport: "boxing", type: "technique")
    create(:exercise, name: "Bandeja", sport: "padel", type: "technique")

    get "/admin/exercises", params: { filter: "quidditch" }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Saco 1-2-3", "Bandeja")
  end

  it "shows a chip per sport and filters by any catalog sport" do
    create(:exercise, name: "Saco 1-2-3", sport: "boxing", type: "technique")
    create(:exercise, name: "Bandeja", sport: "padel", type: "technique")

    get "/admin/exercises", params: { filter: "boxing" }

    expect(response.body).to include("filter=hyrox", "filter=boxing")
    expect(response.body).to include("Saco 1-2-3")
    expect(response.body).not_to include("Bandeja")
  end

  # NUTRI-115
  it "has the gym chip first among the sports, and it also lists the strength exercises" do
    create(:exercise, name: "Press en polea", sport: "gym")
    create(:exercise, name: "Sentadilla", sport: "strength")
    create(:exercise, name: "Bandeja", sport: "padel", type: "technique")

    get "/admin/exercises", params: { filter: "gym" }

    chips = Nokogiri::HTML(response.body).css("a.chip").map { |chip| chip.text.strip }
    expect(chips[3]).to eq("Gimnasio")
    expect(response.body).to include("Press en polea", "Sentadilla")
    expect(response.body).not_to include("Bandeja")
  end
end
