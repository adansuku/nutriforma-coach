# frozen_string_literal: true

require "rails_helper"

# NUTRI-054 acceptance, end to end over HTTP: the coach applies a training
# block, the linked client sees it, reports on it and the feedback reaches
# the client's file in the coach panel.
RSpec.describe "Coach plan to client feedback flow", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:client) { create(:user) }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:today) { Date.new(2027, 1, 13) }
  let(:block) { session_block(organization, name: "Fuerza del club", exercises: 1, allow_substitutions: false) }

  around { |example| travel_to(Time.utc(2027, 1, 13, 10)) { example.run } }

  def file_section
    get "/admin/panel/clients/#{link.id}"
    Nokogiri::HTML(response.body).at_css("section[aria-labelledby='ficha-sessions']")
  end

  it "shows the applied session to the client and their feedback to the coach" do
    post "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar/apply",
         params: { block_id: block.id, starts_on: today.iso8601 }, headers: auth_header_for(coach), as: :json
    expect(response).to have_http_status(:created)

    athlete = auth_header_for(client)
    get "/v1/training-plans", headers: athlete
    plan = response.parsed_body.sole
    expect(plan).to include("origin" => "coach")

    get "/v1/training-plans/#{plan['id']}", headers: athlete
    session = response.parsed_body["sessions"].sole
    expect(session).to include("name" => "Fuerza del club", "origin" => "coach", "allow_substitutions" => false,
                               "completed" => false, "skipped" => false, "feedback" => nil)
    exercise = session["exercises"].sole
    expect(exercise).to include("notes" => "n0")
    expect(exercise["prescription"]).to be_present

    post "/v1/session-exercises/#{exercise['session_exercise_id']}/substitute",
         params: { exercise_id: create(:exercise).id }, headers: athlete, as: :json
    expect(response).to have_http_status(:unprocessable_content)

    put "/v1/sessions/#{session['id']}/feedback",
        params: { status: "done", rpe: 8, comment: "Las piernas pesaban" }, headers: athlete, as: :json
    expect(response).to have_http_status(:ok)

    sign_in_coach(coach)
    expect(file_section.text).to include("Fuerza del club", "Hecha", "RPE 8", "Las piernas pesaban")
  end

  # Permission matrix (vision.md): who reads the client's feedback on the file.
  describe "who sees the feedback on the client's file" do
    before do
      session = create(:session, training_plan: create(:training_plan, user: client, starts_on: today),
                                 name: "Sesión privada")
      create(:session_feedback, user: client, session_id: session.id, plan_id: session.training_plan_id,
                                skipped: true, comment: "Nota confidencial")
    end

    def expect_visible_to(user)
      sign_in_coach(user)

      expect(file_section.text).to include("Sesión privada", "Omitida", "Nota confidencial")
    end

    def expect_hidden_from(user)
      sign_in_coach(user)
      get "/admin/panel/clients/#{link.id}"

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Sesión privada", "Nota confidencial")
    end

    it "is visible to the owner" do
      expect_visible_to(create(:membership, :owner, organization: organization).user)
    end

    it "is visible to an assigned assistant" do
      assistant = create(:membership, :assistant, organization: organization).user
      create(:coach_client_assistant, coach_client: link, assistant: assistant)

      expect_visible_to(assistant)
    end

    it "is 404 for an unassigned assistant" do
      expect_hidden_from(create(:membership, :assistant, organization: organization).user)
    end

    it "is 404 for another organization's owner" do
      expect_hidden_from(create(:membership, :owner).user)
    end

    it "requires a signed-in member" do
      get "/admin/panel/clients/#{link.id}"

      expect(response).to redirect_to("/admin/sign_in")
      expect(response.body).not_to include("Nota confidencial")
    end
  end
end
