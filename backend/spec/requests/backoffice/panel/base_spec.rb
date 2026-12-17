# frozen_string_literal: true

require "rails_helper"

# Access and errors shared by every coach panel screen (NUTRI-073).
RSpec.describe "Coach panel base", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }

  %i[owner coach assistant].each do |role|
    it "opens the home, clients and settings screens for an #{role}" do
      user = create(:user, :coach)
      create(:membership, role: role.to_s, organization: organization, user: user)
      sign_in_coach(user)

      [ "/admin/panel", "/admin/panel/clients", "/admin/panel/settings" ].each do |path|
        get path
        expect(response).to have_http_status(:ok), "expected #{path} to be 200 for #{role}"
        expect(response.body).to include("Club Norte")
      end
    end
  end

  describe "a Pundit denial inside the own organization" do
    # Placeholder screen that the panel's own policies deny, to exercise the
    # 403 handling of Backoffice::Panel::BaseController.
    let(:controller_class) do
      Class.new(Backoffice::Panel::BaseController) do
        def self.name = "Backoffice::Panel::ForbiddenProbeController"

        def show
          authorize current_organization, :update? # configure_organization: owner only
          head :ok
        end
      end
    end

    before do
      stub_const("Backoffice::Panel::ForbiddenProbeController", controller_class)
      # Append a route to the app's routes (the layout needs the real helpers).
      # Outside /admin, whose catch-all is declared earlier and would win.
      Rails.application.routes.disable_clear_and_finalize = true
      Rails.application.routes.draw do
        get "panel-forbidden-probe", to: "backoffice/panel/forbidden_probe#show"
      end
    end

    after do
      Rails.application.routes.disable_clear_and_finalize = false
      Rails.application.reload_routes!
    end

    it "renders the 403 page inside the panel for a role that is not allowed" do
      user = create(:user, :coach)
      create(:membership, :assistant, organization: organization, user: user)
      sign_in_coach(user)

      get "/panel-forbidden-probe"

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"), "Club Norte")
    end
  end
end
