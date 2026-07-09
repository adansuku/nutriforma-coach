# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin session", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }

  it "logs out and redirects to the login" do
    sign_in admin, scope: :admin
    delete "/admin/sign_out"
    expect(response).to redirect_to("/admin/sign_in")
  end
end
