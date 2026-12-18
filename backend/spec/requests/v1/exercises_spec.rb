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
