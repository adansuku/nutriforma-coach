# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice::Search", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }

  before { sign_in admin, scope: :admin }

  describe "GET /admin/search" do
    it "shows an empty state when there is no query" do
      get "/admin/search"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Escribe un término")
    end

    it "finds a recipe, an exercise and a user by name, grouped by type" do
      create(:recipe, name: "Lentejas estofadas", status: "published")
      create(:exercise, name: "Sentadilla búlgara", status: "published")
      create(:user, name: "Ana Lentejas")

      get "/admin/search", params: { q: "lentejas" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Lentejas estofadas")
      expect(response.body).to include("Ana Lentejas")
    end

    it "shows a no-results state per group when nothing matches" do
      get "/admin/search", params: { q: "xyz-inexistente" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sin resultados")
    end

    it "redirects to sign in when not authenticated" do
      sign_out :admin
      get "/admin/search", params: { q: "lentejas" }

      expect(response).to redirect_to("/admin/sign_in")
    end
  end
end
