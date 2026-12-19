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

    %w[boxing padel].each do |sport|
      it "accepts a catalog sport the engine doesn't plan, like #{sport} (NUTRI-049)" do
        params[:profile][:sport] = sport
        post "/v1/profiles", params: params, headers: headers, as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body["sport"]).to eq(sport)
        expect(user.reload.profile.sport).to eq(sport)
      end
    end

    it "accepts a newly added active sport (NUTRI-108)" do
      Sport.create!(key: "judo", position: 11)
      params[:profile][:sport] = "judo"
      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["sport"]).to eq("judo")
    end

    it "requires authentication (401, nothing created)" do
      expect { post "/v1/profiles", params: params, as: :json }.not_to change(Profile, :count)

      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a deactivated sport (422, NUTRI-108)" do
      Sport.find_by!(key: "padel").update!(active: false)
      params[:profile][:sport] = "padel"

      post "/v1/profiles", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.profile).to be_nil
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

    %w[boxing padel].each do |sport|
      it "saves #{sport} as the profile's sport (NUTRI-108)" do
        create(:profile, user: user)
        put "/v1/profiles", params: { profile: { sport: sport } }, headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(user.profile.reload.sport).to eq(sport)
      end
    end

    it "requires authentication (401, nothing changed) (NUTRI-108)" do
      profile = create(:profile, user: user, sport: "trail")

      put "/v1/profiles", params: { profile: { sport: "boxing" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(profile.reload.sport).to eq("trail")
    end

    it "saves a profile resubmitting its stored, now deactivated sport (NUTRI-108)" do
      create(:profile, user: user, sport: "padel")
      Sport.find_by!(key: "padel").update!(active: false)

      put "/v1/profiles", params: { profile: { sport: "padel", goal: "health" } }, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(user.profile.reload).to have_attributes(sport: "padel", goal: "health")
    end

    it "enqueues a plan regeneration when a plan already exists (NUTRI-021)" do
      create(:profile, user: user, goal: "lose_fat")
      create(:nutrition_plan, user: user, week: 1)

      expect do
        put "/v1/profiles", params: { profile: { goal: "strength" } }, headers: headers, as: :json
      end.to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, reason: "profile_changed")
    end

    context "with food_aversions (NUTRI-041)" do
      before { create(:profile, user: user) }

      it "stores and returns the free text" do
        put "/v1/profiles", params: { profile: { food_aversions: "  Sin hígado\nni coliflor " } },
                            headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["food_aversions"]).to eq("Sin hígado\nni coliflor")
        get "/v1/profiles/me", headers: headers
        expect(response.parsed_body["food_aversions"]).to eq("Sin hígado\nni coliflor")
      end

      it "clears it when sent blank" do
        user.profile.update!(food_aversions: "pescado")
        put "/v1/profiles", params: { profile: { food_aversions: "" } }, headers: headers, as: :json

        expect(response.parsed_body["food_aversions"]).to be_nil
      end

      it "rejects more than 1000 characters with a localized 422" do
        put "/v1/profiles", params: { profile: { food_aversions: "a" * 1001 } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to start_with("Las aversiones")
        expect(user.profile.reload.food_aversions).to be_nil
      end
    end

    context "with secondary_goal (NUTRI-042)" do
      before { create(:profile, user: user) }

      it "stores and returns the free text" do
        put "/v1/profiles", params: { profile: { secondary_goal: "  Correr un 10k\ny ganar fuerza " } },
                            headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["secondary_goal"]).to eq("Correr un 10k\ny ganar fuerza")
        get "/v1/profiles/me", headers: headers
        expect(response.parsed_body["secondary_goal"]).to eq("Correr un 10k\ny ganar fuerza")
      end

      it "clears it when sent blank" do
        user.profile.update!(secondary_goal: "10k")
        put "/v1/profiles", params: { profile: { secondary_goal: "" } }, headers: headers, as: :json

        expect(response.parsed_body["secondary_goal"]).to be_nil
      end

      it "rejects more than 120 characters with a localized 422" do
        put "/v1/profiles", params: { profile: { secondary_goal: "a" * 121 } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to start_with("El objetivo secundario")
        expect(user.profile.reload.secondary_goal).to be_nil
      end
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

    context "with meal_times (NUTRI-023)" do
      before do
        create(:profile, user: user, goal: "lose_fat", meal_times: { "breakfast" => "07:30" })
        create(:nutrition_plan, user: user, week: 1)
      end

      it "returns the full schedule (defaults + overrides) on GET" do
        get "/v1/profiles/me", headers: headers

        expect(response.parsed_body["meal_times"]).to eq(
          "breakfast" => "07:30", "lunch" => "14:00", "snack" => "17:30", "dinner" => "21:00"
        )
      end

      it "merges a partial update into the stored overrides" do
        put "/v1/profiles", params: { profile: { meal_times: { dinner: "20:30" } } }, headers: headers, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["meal_times"]).to include("breakfast" => "07:30", "dinner" => "20:30")
        expect(user.profile.reload.meal_times).to eq("breakfast" => "07:30", "dinner" => "20:30")
      end

      it "drops an override sent as null, back to the default" do
        put "/v1/profiles", params: { profile: { meal_times: { breakfast: nil } } }, headers: headers, as: :json

        expect(response.parsed_body["meal_times"]["breakfast"]).to eq("08:00")
        expect(user.profile.reload.meal_times).to eq({})
      end

      it "does not regenerate the plans for a meal_times-only update" do
        expect do
          put "/v1/profiles", params: { profile: { meal_times: { dinner: "20:30" } } }, headers: headers, as: :json
        end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
      end

      it "regenerates when a generation field changes alongside meal_times" do
        expect do
          put "/v1/profiles", params: { profile: { goal: "strength", meal_times: { dinner: "20:30" } } },
                              headers: headers, as: :json
        end.to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, reason: "profile_changed")
      end

      it "runs the regeneration in the request's X-Time-Zone (ActiveJob keeps it)" do
        put "/v1/profiles", params: { profile: { goal: "strength" } },
                            headers: headers.merge("X-Time-Zone" => "America/New_York"), as: :json

        job = ActiveJob::Base.queue_adapter.enqueued_jobs.find { |j| j["job_class"] == "RegenerateWeeklyPlansJob" }
        expect(job["timezone"]).to eq("America/New_York")
      end

      it "does not regenerate when nothing changed" do
        expect do
          put "/v1/profiles", params: { profile: { goal: "lose_fat" } }, headers: headers, as: :json
        end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
      end

      it "rejects an unknown meal with a localized 422" do
        put "/v1/profiles", params: { profile: { meal_times: { brunch: "10:00" } } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq("El horario de comidas incluye comidas no admitidas: brunch")
        expect(user.profile.reload.meal_times).to eq("breakfast" => "07:30")
      end

      it "rejects an out-of-range time with a localized 422" do
        put "/v1/profiles", params: { profile: { meal_times: { dinner: "25:00" } } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to start_with("El horario de comidas debe usar horas en formato HH:MM")
        expect(response.parsed_body["error"]).to include("25:00")
      end

      # T1 coverage audit: malformed payloads never reach a 500.
      [ "20:30", [ "20:30" ] ].each do |value|
        it "ignores a non-object meal_times (#{value.inspect}) without failing" do
          put "/v1/profiles", params: { profile: { meal_times: value } }, headers: headers, as: :json

          expect(response).to have_http_status(:ok)
          expect(user.profile.reload.meal_times).to eq("breakfast" => "07:30")
        end
      end

      [ { "at" => "20:30" }, 2030, true ].each do |value|
        it "rejects a non-string time (#{value.inspect}) with a 422" do
          put "/v1/profiles", params: { profile: { meal_times: { dinner: value } } }, headers: headers, as: :json

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body["error"]).to start_with("El horario de comidas")
          expect(user.profile.reload.meal_times).to eq("breakfast" => "07:30")
        end
      end

      it "does not enqueue a regeneration when the update is rejected" do
        expect do
          put "/v1/profiles", params: { profile: { goal: "strength", meal_times: { dinner: "9pm" } } },
                              headers: headers, as: :json
        end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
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
