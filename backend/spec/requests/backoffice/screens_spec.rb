# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice screens", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }

  before { sign_in admin, scope: :admin }

  describe "foods" do
    it "lists and creates" do
      create(:food, name: "Lenteja")
      get "/admin/foods"
      expect(response.body).to include("Lenteja")

      expect do
        post "/admin/foods", params: { food: { name: "Avena", kcal_100g: 380, status: "published",
                                                allergens: [ "gluten, avena" ] } }
      end.to change(Food, :count).by(1)
      expect(Food.find_by(name: "Avena").allergens).to contain_exactly("gluten", "avena")
    end
  end

  describe "exercises" do
    it "lists and creates" do
      create(:exercise, name: "Sentadilla")
      get "/admin/exercises"
      expect(response.body).to include("Sentadilla")

      expect do
        post "/admin/exercises", params: { exercise: { name: "Zancada", type: "strength",
                                                       sport: "strength", status: "published" } }
      end.to change(Exercise, :count).by(1)
    end
  end

  describe "users" do
    it "lists, shows and updates subscription" do
      user = create(:user, subscription: "free")
      get "/admin/users"
      expect(response).to have_http_status(:ok)

      get "/admin/users/#{user.id}"
      expect(response).to have_http_status(:ok)

      patch "/admin/users/#{user.id}/subscription", params: { user: { subscription: "pro" } }
      expect(user.reload.subscription).to eq("pro")
    end
  end

  describe "ai_review" do
    it "shows the empty state when nothing is pending" do
      get "/admin/ai_review"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Nada pendiente")
    end
  end
end
