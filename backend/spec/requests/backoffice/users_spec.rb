# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice users", type: :request do
  let(:target_user) { create(:user, subscription: "free") }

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
