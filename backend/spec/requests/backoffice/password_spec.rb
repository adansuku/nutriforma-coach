# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin password recovery", type: :request do
  let(:admin) { create(:admin, email: "staff@test.com") }

  let(:devise_english_defaults) do
    [ "Forgot your password?", "Send me password reset instructions", "Change your password",
      "Change my password", "New password", "Confirm new password", "Log in", "characters minimum" ]
  end

  def expect_no_english_defaults
    devise_english_defaults.each { |text| expect(response.body).not_to include(text) }
  end

  describe "GET /admin/password/new" do
    it "renders the forgot-password form in Spanish with the auth layout" do
      get "/admin/password/new"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(
        I18n.t("devise.passwords.new.title"),
        I18n.t("devise.passwords.new.submit"),
        I18n.t("devise.shared.links.sign_in"),
        I18n.t("backoffice.auth.brand")
      )
      expect(response.body).not_to include("backoffice-search")
      expect_no_english_defaults
    end
  end

  describe "POST /admin/password" do
    before { ActionMailer::Base.deliveries.clear }

    it "sends the reset e-mail in Spanish and redirects with a Spanish notice" do
      perform_enqueued_jobs { post "/admin/password", params: { admin: { email: admin.email } } }

      expect(response).to redirect_to("/admin/sign_in")
      follow_redirect!
      expect(response.body).to include(I18n.t("password_reset.panel_requested"))

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ admin.email ])
      expect(mail.subject).to eq(I18n.t("devise.mailer.reset_password_instructions.subject"))
      body = mail.body.encoded
      expect(body).to include(
        I18n.t("devise.mailer.reset_password_instructions.greeting", email: admin.email),
        I18n.t("devise.mailer.reset_password_instructions.action"),
        "/admin/password/edit?reset_password_token="
      )
      expect(body).not_to include("Hello", "Someone has requested", "Change my password")
    end

    # NUTRI-103: it used to say «Email no encontrado», which revealed the accounts.
    it "answers an unknown e-mail the same way and sends nothing" do
      perform_enqueued_jobs { post "/admin/password", params: { admin: { email: "nobody@test.com" } } }

      expect(response).to redirect_to("/admin/sign_in")
      follow_redirect!
      expect(response.body).to include(I18n.t("password_reset.panel_requested"))
      expect(response.body).not_to include("Email no encontrado")
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end

  describe "GET /admin/password/edit" do
    it "renders the reset form in Spanish" do
      token = admin.send(:set_reset_password_token)
      get "/admin/password/edit", params: { reset_password_token: token }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(
        I18n.t("devise.passwords.edit.title"),
        I18n.t("devise.passwords.edit.new_password"),
        I18n.t("devise.passwords.edit.confirm_new_password"),
        I18n.t("devise.passwords.edit.minimum_length", count: Devise.password_length.min),
        I18n.t("devise.passwords.edit.submit"),
        I18n.t("backoffice.auth.brand")
      )
      expect_no_english_defaults
    end

    it "sends a visitor without token back to the login with a Spanish alert" do
      get "/admin/password/edit"

      expect(response).to redirect_to("/admin/sign_in")
      follow_redirect!
      expect(response.body).to include(I18n.t("devise.passwords.no_token"))
    end
  end

  describe "PUT /admin/password" do
    let!(:token) { admin.send(:set_reset_password_token) }

    it "shows Spanish validation errors when the confirmation does not match" do
      put "/admin/password", params: { admin: { reset_password_token: token, password: "newpass123",
                                                password_confirmation: "other123" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("devise.shared.error_messages.title", count: 1))
      expect(response.body).to include("no coincide")
      expect_no_english_defaults
    end

    it "explains in Spanish that an expired or wrong link is not valid" do
      put "/admin/password", params: { admin: { reset_password_token: "wrong", password: "newpass123",
                                                password_confirmation: "newpass123" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("El enlace para restablecer la contraseña no es válido")
      expect(response.body).not_to include("Reset password token")
    end

    it "changes the password, signs in and lands on the panel" do
      put "/admin/password", params: { admin: { reset_password_token: token, password: "newpass123",
                                                password_confirmation: "newpass123" } }

      expect(response).to redirect_to("/admin")
      expect(admin.reload.valid_password?("newpass123")).to be(true)
      follow_redirect!
      expect(response.body).to include(I18n.t("devise.passwords.updated"))
    end

    # What the browser really sends: the form is a POST with `_method=put`.
    it "accepts the reset form as the browser submits it (POST with _method=put)" do
      post "/admin/password", params: { _method: "put", admin: { reset_password_token: token, password: "newpass123",
                                                                 password_confirmation: "newpass123" } }

      expect(response).to redirect_to("/admin")
      expect(admin.reload.valid_password?("newpass123")).to be(true)
    end

    it "answers 422, not an error page, to a null byte and keeps the link usable" do
      put "/admin/password", params: { admin: { reset_password_token: token, password: "new\u0000pass123",
                                                password_confirmation: "new\u0000pass123" } }

      expect(response).to have_http_status(:unprocessable_content)
      page = Nokogiri::HTML(response.body)
      expect(page.text).to include("no es válid")
      expect(page.css("input[type=password]").pluck("value")).to all(be_nil)

      put "/admin/password", params: { admin: { reset_password_token: page.at("#admin_reset_password_token")["value"],
                                                password: "newpass123", password_confirmation: "newpass123" } }
      expect(response).to redirect_to("/admin")
    end

    it "signs out the coach who was using this browser, as the sign-in does" do
      sign_in_coach(create(:membership, :owner).user)

      put "/admin/password", params: { admin: { reset_password_token: token, password: "newpass123",
                                                password_confirmation: "newpass123" } }

      expect(response).to redirect_to("/admin")
      get "/admin/panel"
      expect(response).to redirect_to("/admin")
    end

    it "keeps the coach's session when the new password is refused" do
      sign_in_coach(create(:membership, :owner).user)

      put "/admin/password", params: { admin: { reset_password_token: token, password: "abc", password_confirmation: "abc" } }

      expect(response).to have_http_status(:unprocessable_content)
      get "/admin/panel"
      expect(response).to have_http_status(:ok)
    end

    it "does not accept a member's token, which stays usable on its own page" do
      member = create(:membership, :owner).user
      member_token = member.send(:set_reset_password_token)

      put "/admin/password", params: { admin: { reset_password_token: member_token, password: "newpass123",
                                                password_confirmation: "newpass123" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(member.reload.valid_password?("password123")).to be(true)
      get "/admin/reset_password", params: { token: member_token }
      expect(response).to have_http_status(:ok)
    end
  end

  it "does not bring back a support mode left open when the admin's session fell" do
    organization = create(:organization)
    sign_in admin, scope: :admin
    post "/admin/organizations/#{organization.id}/support"
    admin.update!(password: "changed-elsewhere")
    get "/admin"
    expect(response).to redirect_to("/admin/sign_in")
    token = admin.send(:set_reset_password_token)

    put "/admin/password", params: { admin: { reset_password_token: token, password: "newpass123",
                                              password_confirmation: "newpass123" } }

    get "/admin/panel"
    expect(response).to redirect_to("/admin")
  end
end
