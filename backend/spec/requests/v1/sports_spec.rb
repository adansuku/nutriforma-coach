# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Sports", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "GET /v1/sports" do
    it "lists active sports ordered by position, with i18n names" do
      get "/v1/sports", headers: headers

      expect(response).to have_http_status(:ok)
      keys = response.parsed_body.map { |s| s["key"] }
      expect(keys).to eq(%w[gym trail road strength boxing padel hyrox crossfit cycling swimming general])
    end

    it "serializes the contract shape" do
      get "/v1/sports", headers: headers

      boxing = response.parsed_body.find { |s| s["key"] == "boxing" }
      expect(boxing).to include("name" => "Boxeo", "icon" => "hand-right-outline", "engine_supported" => false)
      expect(boxing["session_types"]).to include({ "key" => "bag_work", "name" => "Saco" })
      expect(boxing["metrics"]).to include({ "key" => "rounds", "name" => "Asaltos / rondas" })
      expect(response.parsed_body.find { |s| s["key"] == "trail" }["engine_supported"]).to be true
    end

    it "lists a newly added active sport without code changes (NUTRI-108)" do
      Sport.create!(key: "judo", position: 12)

      get "/v1/sports", headers: headers

      expect(response.parsed_body.last).to include("key" => "judo", "name" => "Judo", "engine_supported" => false)
    end

    it "omits inactive sports" do
      Sport.find_by!(key: "swimming").update!(active: false)

      get "/v1/sports", headers: headers

      expect(response.parsed_body.map { |s| s["key"] }).not_to include("swimming")
    end

    it "requires authentication" do
      get "/v1/sports"
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
