# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Exercises", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "GET /v1/exercises" do
    it "lists only published exercises" do
      create(:exercise, name: "Squat")
      create(:exercise, :draft, name: "Secret")

      get "/v1/exercises", headers: headers

      expect(response).to have_http_status(:ok)
      names = response.parsed_body.map { |e| e["name"] }
      expect(names).to include("Squat")
      expect(names).not_to include("Secret")
    end

    it "filters by sport and level" do
      create(:exercise, sport: "trail", level: "beginner", name: "Match")
      create(:exercise, sport: "strength", level: "advanced", name: "NoMatch")

      get "/v1/exercises", params: { sport: "trail", level: "beginner" }, headers: headers

      names = response.parsed_body.map { |e| e["name"] }
      expect(names).to eq([ "Match" ])
    end

    context "with alternative_to (NUTRI-114)" do
      let(:squat) { create(:exercise, name: "Sentadilla", sport: "strength", muscle_group: "legs") }

      def alternatives(exercise)
        get "/v1/exercises", params: { alternative_to: exercise.id }, headers: headers
        response.parsed_body.map { |item| item["name"] }
      end

      before do
        create(:exercise, name: "Zancada", sport: "strength", muscle_group: "legs")
        create(:exercise, name: "Bici suave", sport: "general", muscle_group: "legs")
        create(:exercise, name: "Press banca", sport: "strength", muscle_group: "chest")
        create(:exercise, name: "Pádel: split step", sport: "padel", muscle_group: "legs", engine_candidate: false)
        create(:exercise, name: "Hack squat", sport: "strength", muscle_group: "legs", engine_candidate: false)
      end

      it "lists by name the same muscle group of its sport or general, without other sports or itself" do
        expect(alternatives(squat)).to eq([ "Bici suave", "Zancada" ])
      end

      it "offers unreviewed exercises only for an exercise the engine doesn't prescribe" do
        press = create(:exercise, name: "Prensa a una pierna", sport: "strength", muscle_group: "legs", engine_candidate: false)

        expect(alternatives(press)).to eq([ "Bici suave", "Hack squat", "Zancada" ])
      end

      it "is 404 for an exercise the user can't see" do
        hidden = create(:exercise, organization: create(:organization), muscle_group: "legs")

        get "/v1/exercises", params: { alternative_to: hidden.id }, headers: headers
        expect(response).to have_http_status(:not_found)

        get "/v1/exercises", params: { alternative_to: [ hidden.id ] }, headers: headers
        expect(response).to have_http_status(:not_found)
      end

      it "lists the sport's alternatives of a coach's private exercise in the user's plan" do
        own = create(:exercise, name: "Salida lateral", organization: create(:organization), sport: "padel", muscle_group: "legs")
        create(:session_exercise, exercise: own, session: create(:session, training_plan: create(:training_plan, user: user)))

        expect(alternatives(own)).to eq([ "Bici suave", "Pádel: split step" ])
      end
    end

    # NUTRI-115
    context "with the gym sport" do
      before do
        create(:exercise, name: "Prensa", sport: "gym", muscle_group: "legs")
        create(:exercise, name: "Sentadilla", sport: "strength", muscle_group: "legs")
        create(:exercise, name: "Split step", sport: "padel", muscle_group: "legs")
      end

      def listed(**params)
        get "/v1/exercises", params: params, headers: headers
        response.parsed_body.map { |e| e["name"] }
      end

      it "lists gym and strength exercises for ?sport=gym, only strength for ?sport=strength" do
        expect(listed(sport: "gym")).to contain_exactly("Prensa", "Sentadilla")
        expect(listed(sport: "strength")).to eq([ "Sentadilla" ])
      end

      it "offers strength alternatives to a gym exercise, not gym ones to a strength exercise" do
        expect(listed(alternative_to: Exercise.find_by!(name: "Prensa").id)).to eq([ "Sentadilla" ])
        expect(listed(alternative_to: Exercise.find_by!(name: "Sentadilla").id)).to be_empty
      end
    end

    context "with sports beyond running/strength (NUTRI-049)" do
      before do
        create(:exercise, name: "Saco 1-2-3", type: "technique", sport: "boxing",
                          metrics: %w[rounds work_seconds rest_seconds])
        create(:exercise, name: "Bandeja", type: "technique", sport: "padel", metrics: %w[sets reps])
      end

      it "returns only boxing exercises, with their metrics, for ?sport=boxing" do
        get "/v1/exercises", params: { sport: "boxing" }, headers: headers

        expect(response.parsed_body.map { |e| e["name"] }).to eq([ "Saco 1-2-3" ])
        expect(response.parsed_body.first["metrics"]).to eq(%w[rounds work_seconds rest_seconds])
      end

      it "returns only padel exercises for ?sport=padel" do
        get "/v1/exercises", params: { sport: "padel" }, headers: headers

        expect(response.parsed_body.map { |e| e["name"] }).to eq([ "Bandeja" ])
        expect(response.parsed_body.first["metrics"]).to eq(%w[sets reps])
      end

      it "includes the metrics in the detail endpoint" do
        boxing = Exercise.find_by!(name: "Saco 1-2-3")

        get "/v1/exercises/#{boxing.id}", headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("sport" => "boxing", "type" => "technique",
                                                "metrics" => %w[rounds work_seconds rest_seconds])
      end

      it "returns an empty list for a sport that doesn't exist" do
        get "/v1/exercises", params: { sport: "quidditch" }, headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq([])
      end
    end

    it "requires authentication" do
      get "/v1/exercises"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET /v1/exercises/:id" do
    it "returns a published exercise" do
      exercise = create(:exercise)
      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(exercise.id)
    end

    it "includes the instructions in the detail" do
      exercise = create(:exercise, instructions: "Step one\nStep two")
      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response.parsed_body["instructions"]).to eq("Step one\nStep two")
    end

    it "returns nil instructions when there are none" do
      exercise = create(:exercise, instructions: nil)
      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response.parsed_body).to have_key("instructions")
      expect(response.parsed_body["instructions"]).to be_nil
    end

    it "keeps the list free of instructions" do
      create(:exercise, instructions: "Hidden")
      get "/v1/exercises", headers: headers

      expect(response.parsed_body.first).not_to have_key("instructions")
    end

    it "returns 404 for a draft exercise" do
      exercise = create(:exercise, :draft)
      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
