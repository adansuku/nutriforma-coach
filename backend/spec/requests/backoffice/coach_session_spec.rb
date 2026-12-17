# frozen_string_literal: true

require "rails_helper"

# One login for /admin (NUTRI-073): staff (Admin) first, then organization
# members into the coach panel (Warden scope :coach, cookie session, no JWT).
RSpec.describe "Coach session in the backoffice", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:coach) { create(:user, :coach, email: "laura@test.com", name: "Laura Gil") }

  def login(email, password)
    post "/admin/sign_in", params: { admin: { email: email, password: password } }
  end

  describe "POST /admin/sign_in" do
    %i[owner coach assistant].each do |role|
      it "signs an organization #{role} in to the coach panel" do
        create(:membership, role: role.to_s, organization: organization, user: coach)

        login(coach.email, "password123")

        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to("/admin/panel")
        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(I18n.t("devise.sessions.signed_in"), "Club Norte")
      end
    end

    it "matches the email ignoring case and surrounding spaces, as Devise does" do
      create(:membership, :owner, organization: organization, user: coach)

      login("  LAURA@test.com ", "password123")

      expect(response).to redirect_to("/admin/panel")
    end

    it "never dispatches a JWT for the coach session" do
      create(:membership, organization: organization, user: coach)

      login(coach.email, "password123")

      expect(response.headers["Authorization"]).to be_nil
    end

    context "with an athlete account (no membership)" do
      let!(:athlete) { create(:user, email: "runner@test.com") }

      it "re-renders the login telling them to use the app, without signing in" do
        login(athlete.email, "password123")

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(I18n.t("backoffice.auth.app_only_account"))
        expect(response.body).to include("entra desde la app de Nutriforma")
        expect(response.body).to include('value="runner@test.com"')

        get "/admin/panel"
        expect(response).to redirect_to("/admin/sign_in")
      end

      it "also answers 422 to a Turbo submission" do
        post "/admin/sign_in", params: { admin: { email: athlete.email, password: "password123" } },
                               headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.media_type).to eq("text/html")
        expect(response.body).to include(I18n.t("backoffice.auth.app_only_account"))
      end
    end

    it "keeps the invalid credentials message for a member with a wrong password" do
      create(:membership, organization: organization, user: coach)

      login(coach.email, "wrong-password")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email o contraseña no válidos.")
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "keeps the invalid credentials message for an unknown email" do
      login("nobody@test.com", "password123")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email o contraseña no válidos.")
    end

    it "still signs staff in to the staff dashboard" do
      admin = create(:admin, email: "staff@test.com")

      login(admin.email, "password123")

      expect(response).to redirect_to("/admin")
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("backoffice.rail.recipes"))
    end

    it "lets the Admin win when an Admin and a User share the email" do
      create(:admin, email: "both@test.com")
      create(:membership, organization: organization, user: create(:user, :coach, email: "both@test.com"))

      login("both@test.com", "password123")

      expect(response).to redirect_to("/admin")
      get "/admin/panel"
      expect(response).to redirect_to("/admin")
    end

    it "signs the coach out when an Admin signs in" do
      create(:membership, organization: organization, user: coach)
      admin = create(:admin)
      sign_in_coach(coach)

      login(admin.email, "password123")
      get "/admin/panel"

      expect(response).to redirect_to("/admin")
    end
  end

  describe "GET /admin/sign_in" do
    it "sends a signed-in coach to the panel" do
      create(:membership, organization: organization, user: coach)
      sign_in_coach(coach)

      get "/admin/sign_in"

      expect(response).to redirect_to("/admin/panel")
    end
  end

  describe "routing by who is signed in" do
    before { create(:membership, organization: organization, user: coach) }

    it "sends a coach from / and from staff screens to the panel" do
      sign_in_coach(coach)

      [ "/", "/admin", "/admin/users", "/admin/recipes", "/admin/search" ].each do |path|
        get path
        expect(response).to redirect_to("/admin/panel"), "expected #{path} to redirect to the panel"
      end
    end

    it "sends an admin from the panel to the staff dashboard" do
      sign_in create(:admin), scope: :admin

      get "/admin/panel"

      expect(response).to redirect_to("/admin")
    end

    it "sends anonymous visitors to the login" do
      [ "/", "/admin", "/admin/panel", "/admin/panel/clients", "/admin/panel/calendar" ].each do |path|
        get path
        expect(response).to redirect_to("/admin/sign_in"), "expected #{path} to redirect to the login"
      end
    end
  end

  describe "DELETE /admin/sign_out" do
    before { create(:membership, organization: organization, user: coach) }

    it "signs a coach out from the real form (POST with _method=delete)" do
      sign_in_coach(coach)

      post "/admin/sign_out", params: { _method: "delete" }

      expect(response).to redirect_to("/admin/sign_in")
      follow_redirect!
      expect(response.body).to include(I18n.t("devise.sessions.signed_out"))
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "still signs an admin out" do
      sign_in create(:admin), scope: :admin

      post "/admin/sign_out", params: { _method: "delete" }

      expect(response).to redirect_to("/admin/sign_in")
      get "/admin"
      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "session invalidation" do
    let!(:membership) { create(:membership, organization: organization, user: coach) }

    before { sign_in_coach(coach) }

    it "kicks a coach whose memberships were removed back to the login" do
      membership.destroy!

      get "/admin/panel"

      expect(response).to redirect_to("/admin/sign_in")
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.access.no_memberships"))
      create(:membership, organization: organization, user: coach)
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in") # The scope was signed out.
    end

    it "ends the coach session when the password changes" do
      coach.update!(password: "brand-new-pass")

      get "/admin/panel"

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "the API stays on JWT" do
    before { create(:membership, organization: organization, user: coach) }

    it "does not authenticate /v1 with the coach web session" do
      sign_in_coach(coach)

      get "/v1/users/me", as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "still returns a JWT from /v1/auth/login" do
      post "/v1/auth/login", params: { user: { email: coach.email, password: "password123" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.headers["Authorization"]).to start_with("Bearer ")
    end
  end
end
