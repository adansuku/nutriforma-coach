# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin session", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }

  # Devise's built-in (English) view texts that must never reach the panel.
  let(:devise_english_defaults) do
    [ "Log in", "Remember me", "Forgot your password?", "Sign up", "Didn't receive" ]
  end

  it "logs out and redirects to the login" do
    sign_in admin, scope: :admin
    delete "/admin/sign_out"
    expect(response).to redirect_to("/admin/sign_in")
  end

  # The rail's sign-out button is a form: the browser POSTs with a hidden
  # `_method=delete`, which needs Rack::MethodOverride (absent in api_only).
  it "logs out from the HTML form (POST with _method=delete)" do
    sign_in admin, scope: :admin
    post "/admin/sign_out", params: { _method: "delete" }
    expect(response).to redirect_to("/admin/sign_in")
  end

  describe "GET /admin/sign_in" do
    before { get "/admin/sign_in" }

    it "renders the sign-in form in Spanish" do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(
        I18n.t("devise.sessions.new.title"),
        I18n.t("devise.sessions.new.submit"),
        I18n.t("activerecord.attributes.admin.email"),
        I18n.t("activerecord.attributes.admin.password"),
        I18n.t("activerecord.attributes.admin.remember_me"),
        I18n.t("devise.shared.links.forgot_your_password")
      )
      expect(response.body).to include("Iniciar sesión", "Recordarme", "¿Has olvidado tu contraseña?")
    end

    it "shows none of Devise's English defaults" do
      devise_english_defaults.each { |text| expect(response.body).not_to include(text) }
    end

    it "uses the logged-out backoffice layout: tokens and brand, no rail" do
      expect(response.body).to include('<html lang="es">')
      expect(response.body).to match(%r{<link rel="stylesheet" href="/assets/tailwind[^"]*\.css"})
      expect(response.body).to include("<title>#{I18n.t('devise.sessions.new.page_title')}</title>")
      expect(response.body).to include(I18n.t("backoffice.auth.brand"), I18n.t("backoffice.auth.footer"))
      expect(response.body).not_to include("backoffice-search", I18n.t("backoffice.rail.sign_out"))
    end

    it "links to the coach sign-up" do
      link = Nokogiri::HTML(response.body).at("a[href='/admin/sign_up']")
      expect(link.text.strip).to eq(I18n.t("backoffice.auth.sign_in.create_account"))
    end
  end

  describe "POST /admin/sign_in" do
    it "re-renders the form with the Spanish failure message on a wrong password" do
      post "/admin/sign_in", params: { admin: { email: admin.email, password: "wrong" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("devise.failure.invalid", authentication_keys: "Email"))
      expect(response.body).to include("Email o contraseña no válidos.")
      expect(response.body).to include(I18n.t("backoffice.auth.brand"))
      expect(response.body).not_to include("Invalid Email or password")
    end

    # The form is submitted by Turbo (Accept: turbo-stream first): Devise must
    # treat it as navigational and re-render, not answer a bare 401.
    it "re-renders with the Spanish failure message for a Turbo submission" do
      post "/admin/sign_in", params: { admin: { email: admin.email, password: "wrong" } },
                             headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.media_type).to eq("text/html")
      expect(response.body).to include(I18n.t("devise.failure.invalid", authentication_keys: "Email"))
    end

    it "signs in and lands on the panel" do
      post "/admin/sign_in", params: { admin: { email: admin.email, password: "password123" } }

      expect(response).to redirect_to("/admin")
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("devise.sessions.signed_in"))
    end
  end

  describe "athletes' JWT login (/v1/auth) is unaffected by the admin HTML views" do
    let!(:user) { create(:user, email: "athlete@test.com", password: "password123") }

    it "still answers JSON with a token" do
      post "/v1/auth/login", params: { user: { email: user.email, password: "password123" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.headers["Authorization"]).to be_present
      expect(response.parsed_body.dig("user", "email")).to eq(user.email)
    end

    it "still answers a JSON error with a wrong password" do
      post "/v1/auth/login", params: { user: { email: user.email, password: "wrong" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(response.media_type).to eq("application/json")
      expect(response.parsed_body["error"]).to eq(I18n.t("devise.failure.invalid", authentication_keys: "Email"))
    end
  end
end
