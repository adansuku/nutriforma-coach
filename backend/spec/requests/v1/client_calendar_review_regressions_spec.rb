# frozen_string_literal: true

require "rails_helper"

# NUTRI-048 review regressions over HTTP:
#   - only the latest link of a reapply chain is reapplicable (reapplying an
#     already reapplied apply duplicated the block's sessions);
#   - while the link has `engine_plans` on, the engine manages the client's
#     plans: calendar writes are refused (422 engine_plans_enabled), reads
#     still work.
RSpec.describe "V1 client calendar (review regressions)", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:headers) { auth_header_for(coach) }
  let(:base) { "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar" }
  let(:monday) { Date.new(2027, 1, 4) }

  def body
    response.parsed_body
  end

  def expect_calendar_error(code)
    expect(response).to have_http_status(:unprocessable_content)
    expect(body).to include("code" => code, "error" => I18n.t("errors.calendar.#{code}", locale: :es))
  end

  def reapply(operation_id)
    post "#{base}/operations/#{operation_id}/reapply", headers: headers
  end

  def reapplicable_flags
    get "#{base}/operations", headers: headers
    body.to_h { |operation| [ operation["id"], operation["reapplicable"] ] }
  end

  describe "reapplying a chain" do
    let(:strength) { session_block(organization, name: "Fuerza") }
    let(:week) { training_week(organization, { 0 => strength, 3 => strength }) }

    it "refuses the original once reapplied, reapplies the latest link, and frees the original on undo" do
      post "#{base}/apply", params: { block_id: week.id, starts_on: monday.to_s }, headers: headers, as: :json
      original_id = body["operation"]["id"]
      reapply(original_id)
      expect(response).to have_http_status(:created)
      reapply_id = body["operation"]["id"]
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 3 ])
      expect(reapplicable_flags).to eq(original_id => false, reapply_id => true)

      reapply(original_id)
      expect_calendar_error("not_reapplicable")
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 3 ])

      strength.update!(name: "Fuerza v2")
      reapply(reapply_id)
      expect(response).to have_http_status(:created)
      second_id = body["operation"]["id"]
      expect(dated_sessions(client)).to eq([ [ monday, "Fuerza v2" ], [ monday + 3, "Fuerza v2" ] ])
      expect(reapplicable_flags).to eq(original_id => false, reapply_id => false, second_id => true)

      post "#{base}/undo", headers: headers # undoes the second reapply
      post "#{base}/undo", headers: headers # undoes the first reapply
      expect(dated_sessions(client)).to eq([ [ monday, "Fuerza" ], [ monday + 3, "Fuerza" ] ])
      expect(reapplicable_flags).to eq(original_id => true, reapply_id => false, second_id => false)

      reapply(original_id)
      expect(response).to have_http_status(:created)
      expect(dated_sessions(client)).to eq([ [ monday, "Fuerza v2" ], [ monday + 3, "Fuerza v2" ] ])
    end

    it "lists the operations without one query per operation for the reapplicable flag" do
      3.times do
        post "#{base}/apply", params: { block_id: week.id, starts_on: monday.to_s, mode: "append" }, headers: headers,
                              as: :json
      end
      reapply(body["operation"]["id"])

      queries = []
      counter = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("calendar_operations") }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "#{base}/operations", headers: headers }

      expect(body.size).to eq(4)
      expect(queries.size).to eq(2) # the page and its reapplies
    end
  end

  describe "with the engine managing the client's plans (engine_plans on)" do
    let!(:plan) { create(:training_plan, user: client, starts_on: monday, origin: "coach") }
    let!(:session) { create(:session, training_plan: plan, day: 2, name: "Martes") }
    let!(:meal) { create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: monday), day: 1) }
    let!(:operation) do
      post "#{base}/apply", params: { block_id: session_block(organization).id, starts_on: monday.to_s, mode: "append" },
                            headers: headers, as: :json
      CalendarOperation.find(body["operation"]["id"])
    end

    before { link.update!(engine_plans: true) }

    it "refuses every calendar write with 422 engine_plans_enabled and changes nothing" do
      before = plan_rows(client)
      writes = [
        -> { post "#{base}/apply", params: { block_id: session_block(organization).id, starts_on: monday.to_s }, headers: headers, as: :json },
        lambda {
          post "#{base}/apply", params: { block_id: session_block(organization).id, starts_on: monday.to_s, dry_run: true },
                                headers: headers, as: :json
        },
        lambda {
          post "#{base}/copy", params: { from: monday.to_s, to: (monday + 6).to_s, targets: [ (monday + 7).to_s ] },
                               headers: headers, as: :json
        },
        -> { post "#{base}/move", params: { type: "session", id: session.id, to_date: (monday + 4).to_s }, headers: headers, as: :json },
        -> { post "#{base}/engine-draft", params: { starts_on: (monday + 7).to_s }, headers: headers, as: :json },
        -> { post "#{base}/undo", headers: headers },
        -> { reapply(operation.id) },
        -> { patch "#{base}/sessions/#{session.id}", params: { name: "x" }, headers: headers, as: :json },
        -> { put "#{base}/sessions/#{session.id}/exercises", params: { exercises: [] }, headers: headers, as: :json },
        -> { delete "#{base}/sessions/#{session.id}", headers: headers },
        -> { patch "#{base}/meals/#{meal.id}", params: { servings: 2 }, headers: headers, as: :json },
        -> { delete "#{base}/meals/#{meal.id}", headers: headers }
      ]

      writes.each do |write|
        write.call
        expect_calendar_error("engine_plans_enabled")
      end
      expect(plan_rows(client)).to eq(before)
      expect(operation.reload.undone_at).to be_nil
    end

    it "still reads the calendar and the operations" do
      get base, params: { from: monday.to_s, to: (monday + 6).to_s }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(body["days"].flat_map { |day| day["sessions"] }.map { |row| row["name"] }).to include("Martes")

      get "#{base}/operations", headers: headers
      expect(response).to have_http_status(:ok)
      expect(body.map { |row| row["id"] }).to eq([ operation.id ])
    end

    it "writes again once the coach turns the engine off" do
      link.update!(engine_plans: false)

      post "#{base}/move", params: { type: "session", id: session.id, to_date: (monday + 4).to_s }, headers: headers,
                           as: :json

      expect(response).to have_http_status(:created)
    end
  end
end
