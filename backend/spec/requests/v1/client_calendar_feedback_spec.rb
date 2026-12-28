# frozen_string_literal: true

require "rails_helper"

# NUTRI-054: allow_substitutions and the client's feedback in the coach API.
RSpec.describe "V1 client calendar feedback and substitution lock", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:client) { create(:user) }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:headers) { auth_header_for(coach) }
  let(:base) { "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar" }
  let(:day) { Date.new(2027, 1, 11) }
  let(:session) { create(:session, training_plan: create(:training_plan, user: client, starts_on: day)) }
  let(:meal) { create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: day)) }

  def day_items
    get base, params: { from: day.iso8601, to: day.iso8601 }, headers: headers
    response.parsed_body["days"].sole
  end

  it "returns the lock of sessions and meals and the sessions' feedback" do
    session
    meal
    create(:session_feedback, user: client, session_id: session.id, skipped: true, comment: "Lesión")

    items = day_items

    expect(items["sessions"].sole).to include("allow_substitutions" => true, "skipped" => true,
                                              "feedback" => { "rpe" => nil, "comment" => "Lesión" })
    expect(items["meals"].sole).to include("allow_substitutions" => true)
  end

  it "edits the lock in point edits and keeps it when not sent" do
    patch "#{base}/sessions/#{session.id}", params: { allow_substitutions: false }, headers: headers, as: :json
    expect(response.parsed_body).to include("allow_substitutions" => false, "skipped" => false, "feedback" => nil)
    patch "#{base}/meals/#{meal.id}", params: { allow_substitutions: false }, headers: headers, as: :json
    expect(response.parsed_body).to include("allow_substitutions" => false)

    patch "#{base}/sessions/#{session.id}", params: { name: "Otra" }, headers: headers, as: :json
    patch "#{base}/meals/#{meal.id}", params: { notes: "Con calma" }, headers: headers, as: :json

    expect([ session.reload, meal.reload ].map(&:allow_substitutions)).to eq([ false, false ])
  end

  it "is 422 for a null lock" do
    patch "#{base}/meals/#{meal.id}", params: { allow_substitutions: nil }, headers: headers, as: :json

    expect(response).to have_http_status(:unprocessable_content)
  end

  describe "blocks API" do
    let(:blocks) { "/v1/organizations/#{organization.id}/blocks" }

    it "accepts and returns allow_substitutions, keeping it when a PATCH omits it" do
      post blocks, params: { kind: "meal", name: "Desayuno", allow_substitutions: false }, headers: headers, as: :json
      expect(response.parsed_body).to include("allow_substitutions" => false)
      id = response.parsed_body["id"]

      patch "#{blocks}/#{id}", params: { name: "Otro" }, headers: headers, as: :json

      expect(response.parsed_body).to include("name" => "Otro", "allow_substitutions" => false)
    end

    it "takes the session's lock in from_session unless the request sends one" do
      session.update!(allow_substitutions: false)

      post "#{blocks}/from_session", params: { session_id: session.id, name: "Copia" }, headers: headers, as: :json
      expect(response.parsed_body["allow_substitutions"]).to be(false)

      post "#{blocks}/from_session", params: { session_id: session.id, name: "Abierta", allow_substitutions: true },
                                     headers: headers, as: :json
      expect(response.parsed_body["allow_substitutions"]).to be(true)
    end
  end
end
