# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: an organization's exercise library, favorites and the shared
# scope-first / authorize flow.
RSpec.describe "V1::LibraryExercises", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:path) { "/v1/organizations/#{organization.id}/library/exercises" }
  let(:body) do
    { name: "Jab-cross", type: "technique", muscle_group: "full_body", equipment: "none", sport: "boxing",
      level: "beginner", metrics: %w[rounds], video_url: "https://video.test/1", image_url: "https://img.test/1.jpg",
      image_credit: "Me", instructions: "Jab\nCross" }
  end

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  describe "POST" do
    it "creates a draft exercise of the organization with the contract fields" do
      post path, params: body.merge(ai_origin: { model: "x" }, organization_id: SecureRandom.uuid),
                 headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      json = response.parsed_body
      expect(json.keys).to match_array(%w[id name type muscle_group equipment sport level metrics video_url instructions image_url
                                          image_origin image_credit status organization_id created_by_id
                                          copied_from_id origin favorite updated_at])
      expect(json).to include("name" => "Jab-cross", "type" => "technique", "metrics" => %w[rounds],
                              "instructions" => "Jab\nCross",
                              "image_origin" => "own", "image_credit" => "Me", "status" => "draft",
                              "organization_id" => organization.id, "origin" => "organization",
                              "created_by_id" => coach.id, "copied_from_id" => nil, "favorite" => false)
      expect(Exercise.find(json["id"]).ai_origin).to be_nil
    end

    it "returns 422 with a localized message for invalid metrics" do
      post path, params: body.merge(metrics: %w[watts]), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Métricas")
    end
  end

  describe "GET :id" do
    it "returns 404 for another organization's exercise, even published" do
      foreign = create(:exercise, organization: create(:organization))

      get "#{path}/#{foreign.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_found"))
    end

    it "returns 404 for a non-member and for an unknown id" do
      exercise = create(:exercise, organization: organization)

      get "#{path}/#{exercise.id}", headers: auth_header_for(create(:user, :coach))
      expect(response).to have_http_status(:not_found)

      get "#{path}/#{SecureRandom.uuid}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH" do
    it "lets an assistant edit a draft but never publish it" do
      exercise = create(:exercise, :draft, organization: organization, created_by: coach)

      patch "#{path}/#{exercise.id}", params: { name: "Edited", status: "draft" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["name"]).to eq("Edited")

      patch "#{path}/#{exercise.id}", params: { status: "published" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(exercise.reload.status).to eq("draft")
    end

    it "lets only the owner publish an item without creator" do
      exercise = create(:exercise, :draft, organization: organization, created_by: nil)

      patch "#{path}/#{exercise.id}", params: { status: "published" }, headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:forbidden)

      patch "#{path}/#{exercise.id}", params: { status: "published" }, headers: auth_header_for(owner), as: :json
      expect(response.parsed_body["status"]).to eq("published")
    end

    it "updates the instructions" do
      exercise = create(:exercise, organization: organization, created_by: coach)

      patch "#{path}/#{exercise.id}", params: { instructions: "Step one\nStep two" }, headers: auth_header_for(coach), as: :json

      expect(response.parsed_body["instructions"]).to eq("Step one\nStep two")
      expect(exercise.reload.instructions).to eq("Step one\nStep two")
    end

    it "returns 422 for an unknown status" do
      exercise = create(:exercise, organization: organization, created_by: coach)

      patch "#{path}/#{exercise.id}", params: { status: "archived" }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "DELETE" do
    it "refuses an exercise used in a training plan (422) and keeps the plan row" do
      exercise = create(:exercise, organization: organization, created_by: coach)
      session_exercise = create(:session_exercise, exercise: exercise)

      delete "#{path}/#{exercise.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.in_use"))
      expect(SessionExercise.exists?(session_exercise.id)).to be(true)
    end

    # NUTRI-046 regression: an exercise prescribed in a block is in use too.
    it "refuses an exercise used in a block (422) and keeps the block row" do
      exercise = create(:exercise, organization: organization, created_by: coach)
      block_exercise = create(:block_exercise, block: create(:block, organization: organization), exercise: exercise)

      delete "#{path}/#{exercise.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.in_use"))
      expect(BlockExercise.exists?(block_exercise.id)).to be(true)
    end
  end

  describe "favorites" do
    let(:global) { create(:exercise, name: "Global squat") }

    it "PUT and DELETE are idempotent, per user, and return the item" do
      2.times do
        put "#{path}/#{global.id}/favorite", headers: auth_header_for(coach)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("id" => global.id, "favorite" => true)
      end
      expect(LibraryFavorite.where(user: coach).count).to eq(1)

      get "#{path}/#{global.id}", headers: auth_header_for(assistant)
      expect(response.parsed_body["favorite"]).to be(false)

      get path, params: { favorites: "true" }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |e| e["id"] }).to eq([ global.id ])

      2.times do
        delete "#{path}/#{global.id}/favorite", headers: auth_header_for(coach)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["favorite"]).to be(false)
      end
      expect(LibraryFavorite.count).to eq(0)
    end

    it "is 404 for an item outside the library" do
      foreign = create(:exercise, organization: create(:organization))

      put "#{path}/#{foreign.id}/favorite", headers: auth_header_for(coach)

      expect(response).to have_http_status(:not_found)
      expect(LibraryFavorite.count).to eq(0)
    end
  end

  describe "GET with filters" do
    it "filters by q, origin, status and the exercise fields" do
      create(:exercise, name: "Sentadilla búlgara")
      create(:exercise, :draft, name: "Jab", organization: organization, sport: "boxing", level: "beginner")

      get path, params: { q: "bulgara" }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |e| e["name"] }).to eq([ "Sentadilla búlgara" ])

      get path, params: { origin: "organization", status: "draft", sport: "boxing", level: "beginner" },
                headers: auth_header_for(coach)
      expect(response.parsed_body.map { |e| e["name"] }).to eq([ "Jab" ])
    end
  end
end
