# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 substitutions", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "POST /v1/session-exercises/:id/substitute" do
    it "overwrites the row and records a substitution event" do
      plan = create(:training_plan, user: user)
      session = create(:session, training_plan: plan)
      original = create(:exercise)
      replacement = create(:exercise)
      se = create(:session_exercise, session: session, exercise: original)

      post "/v1/session-exercises/#{se.id}/substitute",
           params: { exercise_id: replacement.id, reason: "disliked" }, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(se.reload.exercise_id).to eq(replacement.id)
      sub = user.substitutions.last
      expect(sub.original_id).to eq(original.id)
      expect(sub.new_id).to eq(replacement.id)
      expect(sub.reason).to eq("disliked")
    end

    it "does not allow substituting another user's plan" do
      other_se = create(:session_exercise)
      post "/v1/session-exercises/#{other_se.id}/substitute",
           params: { exercise_id: create(:exercise).id }, headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /v1/substitutions" do
    it "lists the user's substitutions" do
      create(:substitution, user: user)
      get "/v1/substitutions", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
    end
  end
end
