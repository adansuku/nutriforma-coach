# frozen_string_literal: true

require "rails_helper"

# NUTRI-054: the athlete's side — feedback, plan fields and locked
# substitutions.
RSpec.describe "V1 session feedback", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }
  let(:plan) { create(:training_plan, user: user) }
  let(:session) { create(:session, training_plan: plan, name: "Fuerza A") }
  let!(:row) { create(:session_exercise, session: session, reps: nil, sets: 4, rpe: 7, notes: "Controla la bajada") }

  def put_feedback(body, target = session)
    put "/v1/sessions/#{target.id}/feedback", params: body, headers: headers, as: :json
  end

  def plan_session
    get "/v1/training-plans/#{plan.id}", headers: headers
    response.parsed_body["sessions"].sole
  end

  describe "PUT /v1/sessions/:id/feedback" do
    it "reports a done session" do
      put_feedback(status: "done", rpe: 8, comment: "Bien")

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("session_id" => session.id, "completed" => true, "skipped" => false,
                                              "feedback" => { "rpe" => 8, "comment" => "Bien" })
      expect(response.parsed_body["completed_at"]).to be_present
      expect(plan_session).to include("completed" => true, "skipped" => false,
                                      "feedback" => { "rpe" => 8, "comment" => "Bien" })
    end

    it "answers feedback null when done without rpe or comment" do
      put_feedback(status: "done")

      expect(response.parsed_body).to include("completed" => true, "feedback" => nil)
    end

    it "reports a skipped session, ignoring the rpe" do
      put_feedback(status: "skipped", rpe: 5, comment: "Viaje")

      expect(response.parsed_body).to include("completed" => false, "completed_at" => nil, "skipped" => true,
                                              "feedback" => { "rpe" => nil, "comment" => "Viaje" })
      expect(plan_session).to include("skipped" => true)
    end

    it "is 422 with an error for invalid values" do
      [ { status: "nope" }, {}, { status: "done", rpe: 0 }, { status: "done", comment: "a" * 1001 },
        { status: "done", comment: [ "x" ] } ].each do |body|
        put_feedback(body)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to be_present
      end
      expect(SessionFeedback.count).to eq(0)
    end

    it "is 404 for another user's session and writes nothing" do
      other = create(:session)

      put_feedback({ status: "done" }, other)

      expect(response).to have_http_status(:not_found)
      expect(SessionFeedback.count + Completion.count).to eq(0)
    end

    it "is 401 without a token" do
      put "/v1/sessions/#{session.id}/feedback", params: { status: "done" }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /v1/sessions/:id/feedback" do
    it "puts the session back to pending" do
      put_feedback(status: "done", rpe: 8)

      delete "/v1/sessions/#{session.id}/feedback", headers: headers

      expect(response.parsed_body).to eq("session_id" => session.id, "completed" => false, "completed_at" => nil,
                                         "skipped" => false, "feedback" => nil)
    end

    it "is 404 for another user's session" do
      other = create(:session)
      create(:session_feedback, user: other.training_plan.user, session_id: other.id)

      delete "/v1/sessions/#{other.id}/feedback", headers: headers

      expect(response).to have_http_status(:not_found)
      expect(SessionFeedback.count).to eq(1)
    end

    it "is 401 without a token and keeps the feedback" do
      put_feedback(status: "done", rpe: 8)

      delete "/v1/sessions/#{session.id}/feedback", as: :json

      expect(response).to have_http_status(:unauthorized)
      expect([ SessionFeedback.count, Completion.count ]).to eq([ 1, 1 ])
    end
  end

  describe "the plans" do
    it "returns the lock, the notes and each exercise's prescription" do
      session.update!(allow_substitutions: false, notes: "Calienta bien")

      body = plan_session

      expect(body).to include("allow_substitutions" => false, "notes" => "Calienta bien", "skipped" => false,
                              "feedback" => nil, "origin" => "engine")
      expect(body["exercises"].sole).to include(
        "notes" => "Controla la bajada",
        "prescription" => [ { "key" => "sets", "label" => "Series", "value" => "4" },
                            { "key" => "rpe", "label" => "RPE", "value" => "7" } ]
      )
    end

    it "returns each meal's lock and kcal for its servings" do
      nutrition = create(:nutrition_plan, user: user)
      create(:meal, nutrition_plan: nutrition, recipe: create(:recipe, kcal: 333), servings: 1.5,
                    allow_substitutions: false)

      get "/v1/nutrition-plans/#{nutrition.id}", headers: headers

      expect(response.parsed_body["meals"].sole).to include("allow_substitutions" => false, "kcal" => 500,
                                                            "servings" => 1.5)
    end
  end

  describe "locked substitutions" do
    let(:locked_message) { "Tu entrenador no permite cambiar ejercicios o recetas aquí" }

    it "refuses the exercise of a locked session and writes nothing" do
      session.update!(allow_substitutions: false)
      original = row.exercise_id

      post "/v1/session-exercises/#{row.id}/substitute", params: { exercise_id: create(:exercise).id },
                                                         headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(locked_message)
      expect(row.reload.exercise_id).to eq(original)
      expect(Substitution.count).to eq(0)
    end

    it "refuses the recipe of a locked meal and writes nothing" do
      meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: user), allow_substitutions: false)
      original = meal.recipe_id

      post "/v1/meals/#{meal.id}/substitute", params: { recipe_id: create(:recipe).id }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(locked_message)
      expect(meal.reload.recipe_id).to eq(original)
      expect(Substitution.count).to eq(0)
    end
  end
end
