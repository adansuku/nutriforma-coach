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

    it "returns 404 for a draft exercise" do
      exercise = create(:exercise, :draft)
      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
