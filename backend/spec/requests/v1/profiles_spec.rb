# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Profiles", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "POST /v1/profiles" do
    let(:params) do
      { profile: { age: 34, sex: "male", weight: 78.4, height: 178, goal: "lose_fat",
                   sport: "trail", level: "intermediate", days_per_week: 4,
                   session_minutes: 45, equipment: "gym" } }
    end

    it "creates the profile" do
      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["goal"]).to eq("lose_fat")
      expect(user.reload.profile).to be_present
    end

    it "rejects an invalid goal (422)" do
      params[:profile][:goal] = "fly"
      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "accepts a catalog sport the engine doesn't plan, like boxing (NUTRI-049)" do
      params[:profile][:sport] = "boxing"
      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["sport"]).to eq("boxing")
    end

    it "rejects a sport that is not in the catalog (422)" do
      params[:profile][:sport] = "quidditch"
      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Deporte")
    end
  end

  describe "GET /v1/profiles/me" do
    it "returns the profile" do
      create(:profile, user: user)
      get "/v1/profiles/me", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["user_id"]).to eq(user.id)
    end

    it "returns 404 when there is no profile" do
      get "/v1/profiles/me", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PUT /v1/profiles" do
    it "updates the profile" do
      create(:profile, user: user, goal: "lose_fat")
      put "/v1/profiles", params: { profile: { goal: "strength" } }, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["goal"]).to eq("strength")
    end

    it "enqueues a plan regeneration when a plan already exists (NUTRI-021)" do
      create(:profile, user: user, goal: "lose_fat")
      create(:nutrition_plan, user: user, week: 1)

      expect do
        put "/v1/profiles", params: { profile: { goal: "strength" } }, headers: headers, as: :json
      end.to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, reason: "profile_changed")
    end

    context "with diet_prefs and allergies (NUTRI-022)" do
      before { create(:profile, user: user) }

      it "stores arrays of closed values" do
        put "/v1/profiles", params: { profile: { diet_prefs: %w[vegan gluten_free], allergies: %w[frutos_secos] } },
                            headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["diet_prefs"]).to eq(%w[vegan gluten_free])
        expect(response.parsed_body["allergies"]).to eq(%w[frutos_secos])
      end

      it "rejects an unknown value with a fully localized 422" do
        put "/v1/profiles", params: { profile: { allergies: %w[polen] } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to start_with("Alergias")
        expect(user.profile.reload.allergies).to eq([])
      end

      it "ignores a bare string (legacy free text from the app) instead of failing" do
        put "/v1/profiles", params: { profile: { allergies: "frutos secos", goal: "strength" } },
                            headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(user.profile.reload.allergies).to eq([])
      end
    end

    it "does not enqueue anything when there is no plan yet" do
      create(:profile, user: user, goal: "lose_fat")

      expect do
        put "/v1/profiles", params: { profile: { goal: "strength" } }, headers: headers, as: :json
      end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end
  end

  describe "injuries" do
    before { create(:profile, user: user) }

    it "creates an injury" do
      post "/v1/profiles/injuries", params: { injury: { area: "knee", note: "pain" } },
                                    headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["area"]).to eq("knee")
    end

    it "lists injuries" do
      create(:injury, profile: user.profile)
      get "/v1/profiles/injuries", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
    end

    it "deletes an injury" do
      injury = create(:injury, profile: user.profile)
      delete "/v1/profiles/injuries/#{injury.id}", headers: headers

      expect(response).to have_http_status(:no_content)
      expect(user.profile.injuries).to be_empty
    end
  end
end
