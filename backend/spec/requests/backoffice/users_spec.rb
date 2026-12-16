# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice users", type: :request do
  let(:target_user) { create(:user, subscription: "free") }

  describe "GET /admin/users/:id" do
    it "shows the profile's sport by its i18n name (NUTRI-049)" do
      create(:profile, user: target_user, sport: "boxing")
      sign_in create(:admin, role: "operator"), scope: :admin

      get "/admin/users/#{target_user.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Boxeo")
    end
  end

  describe "PATCH /admin/users/:id/subscription" do
    it "lets a superadmin change the subscription" do
      admin = create(:admin, role: "superadmin")
      sign_in admin, scope: :admin

      patch "/admin/users/#{target_user.id}/subscription", params: { user: { subscription: "pro" } }

      expect(response).to redirect_to("/admin/users/#{target_user.id}")
      expect(target_user.reload.subscription).to eq("pro")
    end

    it "does not let an operator change the subscription" do
      admin = create(:admin, role: "operator")
      sign_in admin, scope: :admin

      patch "/admin/users/#{target_user.id}/subscription", params: { user: { subscription: "pro" } }

      expect(response).to redirect_to("/admin")
      expect(target_user.reload.subscription).to eq("free")
    end
  end
end
