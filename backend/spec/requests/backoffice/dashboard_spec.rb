# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice::Dashboard", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }
  before { sign_in admin, scope: :admin }

  it "renders the dashboard with metrics" do
    create(:recipe, status: "published")
    create(:user)
    get "/admin"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Recetas")
    expect(response.body).to include("Últimos usuarios")
  end
end
