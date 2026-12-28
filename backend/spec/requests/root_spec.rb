# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Root", type: :request do
  it "redirects to the admin login when signed out" do
    get "/"
    expect(response).to redirect_to("/admin/sign_in")
  end

  it "redirects to the dashboard when signed in as admin" do
    admin = Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin")
    sign_in admin, scope: :admin
    get "/"
    expect(response).to redirect_to("/admin")
  end
end
