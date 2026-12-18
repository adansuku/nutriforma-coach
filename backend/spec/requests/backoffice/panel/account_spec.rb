# frozen_string_literal: true

require "rails_helper"

# «Mi cuenta» of an organization member in the coach panel (NUTRI-103).
RSpec.describe "Coach panel account", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:coach) { create(:user, :coach, name: "Laura Gil", email: "laura@club.test") }
  let(:path) { "/admin/panel/account" }
  let(:password_path) { "/admin/panel/account/password" }

  def page
    Nokogiri::HTML(response.body)
  end

  def menu_names
    page.css("nav a[href='/admin/panel/account'] .truncate").map { |node| node.text.strip }.uniq
  end

  def update_account(**attributes)
    patch path, params: { account: { name: coach.name, email: coach.email, current_password: "" }.merge(attributes) }
  end

  def change_password(**attributes)
    patch password_path, params: { account_password: {
      current_password: "password123", password: "nueva-clave", password_confirmation: "nueva-clave"
    }.merge(attributes) }
  end

  # The field carries its error, takes the focus and is the only one to do so.
  def expect_focused_error(id, message)
    field = page.at_css("##{id}")
    expect(field["aria-invalid"]).to eq("true")
    expect(field["aria-describedby"].split).to include("#{id}_error")
    expect(page.at_css("##{id}_error").text).to eq(message)
    expect(page.css("#backoffice-main [autofocus]").pluck("id")).to eq([ id ])
    expect(field["data-controller"]).to eq("reveal-error")
  end

  %w[owner coach assistant].each do |role|
    context "when signed in as #{role}" do
      before do
        create(:membership, organization: organization, user: coach, role: role)
        sign_in_coach(coach)
      end

      it "shows the page and saves the name" do
        get path

        expect(response).to have_http_status(:ok)
        expect(page.at_css("#account_name")["value"]).to eq("Laura Gil")
        expect(page.at_css("#account_email")["value"]).to eq("laura@club.test")
        expect(page.css("#backoffice-main input[type=password][value]")).to be_empty
        expect(page.css("#backoffice-main [autofocus]")).to be_empty

        update_account(name: "Laura Gil Pérez")

        expect(response).to redirect_to(path)
        expect(response).to have_http_status(:see_other)
        follow_redirect!
        expect(response.body).to include("Datos guardados.")
        expect(menu_names).to eq([ "Laura Gil Pérez" ])
      end

      it "links to the page from the menu, with a name and the current mark" do
        get "/admin/panel"
        links = page.css("nav a[href='#{path}']")
        expect(links.size).to eq(2) # rail and mobile menu
        expect(links.pluck("aria-label"))
          .to all(eq("Mi cuenta: Laura Gil · #{I18n.t("organizations.roles.#{role}")}"))
        expect(links.pluck("aria-current")).to all(be_nil)

        get path
        expect(page.css("a[aria-current=page]").pluck("href").uniq).to eq([ path ])
      end

      it "changes the email and the password, and downloads their own data" do
        update_account(email: "nueva@club.test", current_password: "password123")
        expect(response).to redirect_to(path)
        change_password
        expect(response).to redirect_to(path)
        expect(coach.reload).to have_attributes(email: "nueva@club.test")
        expect(coach.valid_password?("nueva-clave")).to be(true)

        get "/admin/panel/account/export"
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.dig("user", "email")).to eq("nueva@club.test")
      end
    end
  end

  context "when signed in" do
    before do
      create(:membership, :owner, organization: organization, user: coach)
      sign_in_coach(coach)
    end

    describe "name and email" do
      it "changes the email with the current password" do
        update_account(email: "Nueva@club.test", current_password: "password123")

        expect(response).to redirect_to(path)
        expect(coach.reload.email).to eq("nueva@club.test")
      end

      it "signs in with the new email only from then on, without closing any session" do
        headers = auth_header_for(coach)

        update_account(email: "nueva@club.test", current_password: "password123")

        get path
        expect(response).to have_http_status(:ok)
        get "/v1/users/me", headers: headers
        expect(response).to have_http_status(:ok)
        delete "/admin/sign_out"
        post "/admin/sign_in", params: { admin: { email: "laura@club.test", password: "password123" } }
        expect(response).to have_http_status(:unprocessable_content)
        sign_in_coach(coach.reload)
      end

      it "asks for the current password to change the email, keeping what was typed" do
        update_account(name: "Otra Persona", email: "nueva@club.test")

        expect(response).to have_http_status(:unprocessable_content)
        expect_focused_error("account_current_password", "Escribe tu contraseña actual.")
        expect(page.at_css("#account_current_password")["aria-describedby"]).to include("account_current_password_hint")
        expect(page.at_css("#account_email")["value"]).to eq("nueva@club.test")
        expect(page.at_css("#account_name")["value"]).to eq("Otra Persona")
        expect(menu_names).to eq([ "Laura Gil" ])
        expect(coach.reload).to have_attributes(name: "Laura Gil", email: "laura@club.test")
      end

      it "shows a wrong current password on its field, never sending it back" do
        update_account(email: "nueva@club.test", current_password: "wrong-password")

        expect(response).to have_http_status(:unprocessable_content)
        expect_focused_error("account_current_password", "La contraseña actual no es correcta.")
        expect(response.body).not_to include("wrong-password")
      end

      it "refuses a blank name and keeps the saved one in the menu" do
        update_account(name: " ")

        expect(response).to have_http_status(:unprocessable_content)
        expect_focused_error("account_name", "Escribe tu nombre.")
        expect(menu_names).to eq([ "Laura Gil" ])
      end

      it "refuses a taken or malformed email on its field" do
        create(:user, email: "ocupado@club.test")

        update_account(email: "ocupado@club.test", current_password: "password123")
        expect(response).to have_http_status(:unprocessable_content)
        expect_focused_error("account_email", "Ya hay otra cuenta con este email.")

        update_account(email: "sin-arroba", current_password: "password123")
        expect(response).to have_http_status(:unprocessable_content)
        expect_focused_error("account_email", "Escribe un email válido.")
      end

      it "refuses null bytes" do
        { name: "Lau\0ra", email: "nue\0va@club.test" }.each do |attribute, value|
          update_account(attribute => value, current_password: "password123\0")
          expect(response).to have_http_status(:unprocessable_content)
          expect(page.at_css("#account_#{attribute}")["aria-invalid"]).to eq("true")
        end
      end

      it "changes only the signed-in account, whatever else is sent" do
        other = create(:user, :coach, name: "Ajena")

        patch path, params: { id: other.id, account: { id: other.id, name: "Laura", email: coach.email, role: "athlete",
                                                       subscription: "elite" } }

        expect(response).to redirect_to(path)
        expect(other.reload.name).to eq("Ajena")
        expect(coach.reload).to have_attributes(name: "Laura", role: "coach", subscription: "free")
      end
    end

    describe "password" do
      it "changes it: the old one no longer works and the new one does" do
        change_password

        expect(response).to redirect_to(path)
        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Contraseña cambiada.")

        delete "/admin/sign_out"
        post "/admin/sign_in", params: { admin: { email: coach.email, password: "password123" } }
        expect(response).to have_http_status(:unprocessable_content)
        sign_in_coach(coach, password: "nueva-clave")
      end

      it "leaves useless a recovery link asked for before" do
        token = coach.send(:set_reset_password_token)

        change_password

        get "/admin/reset_password", params: { token: token }
        expect(response).to have_http_status(:gone)
      end

      it "keeps the JWTs when the change is refused" do
        headers = auth_header_for(coach)

        change_password(current_password: "wrong-one")

        get "/v1/users/me", headers: headers
        expect(response).to have_http_status(:ok)
      end

      it "revokes the JWTs issued before" do
        headers = auth_header_for(coach)
        get "/v1/users/me", headers: headers
        expect(response).to have_http_status(:ok)

        change_password

        get "/v1/users/me", headers: headers
        expect(response).to have_http_status(:unauthorized)
      end

      it "closes the other web sessions and keeps this one, with its active organization" do
        second = create(:organization, name: "Centro Sur")
        create(:membership, organization: second, user: coach)
        patch "/admin/panel/organization", params: { organization_id: second.id }
        session_id = session.id.to_s
        other_browser = open_session
        other_browser.post "/admin/sign_in", params: { admin: { email: coach.email, password: "password123" } }
        other_browser.get path
        expect(other_browser.response).to have_http_status(:ok)

        change_password
        expect(session.id.to_s).not_to eq(session_id)
        other_browser.get path
        expect(other_browser.response.location).to end_with("/admin/sign_in")
        get path
        expect(response).to have_http_status(:ok)
        expect(page.css("select[name=organization_id] option[selected]").map(&:text).uniq).to eq([ "Centro Sur" ])
      end

      {
        "a blank current password" => [ { current_password: "" }, "current_password", "Escribe tu contraseña actual." ],
        "a wrong current password" =>
          [ { current_password: "wrong-one" }, "current_password", "La contraseña actual no es correcta." ],
        "a null byte in the current password" =>
          [ { current_password: "password123\0" }, "current_password", "La contraseña actual no es correcta." ],
        "a blank password" =>
          [ { password: "", password_confirmation: "" }, "password", "Escribe la contraseña nueva." ],
        "a short password" => [ { password: "12345", password_confirmation: "12345" }, "password",
                                "La contraseña es demasiado corta (6 caracteres mínimo)." ],
        "a long password" => [ { password: "a" * 129, password_confirmation: "a" * 129 }, "password",
                               "La contraseña es demasiado larga (128 caracteres máximo)." ],
        "a null byte in the password" => [ { password: "nueva\0clave", password_confirmation: "nueva\0clave" }, "password",
                                           "La contraseña tiene caracteres no válidos." ],
        "another confirmation" =>
          [ { password_confirmation: "otra-clave" }, "password_confirmation", "Las contraseñas no coinciden." ]
      }.each do |description, (attributes, field, message)|
        it "refuses #{description} on its field, never sending a password back" do
          change_password(**attributes)

          expect(response).to have_http_status(:unprocessable_content)
          expect_focused_error("account_password_#{field}", message)
          expect(page.css("input[type=password][value]")).to be_empty
          expect(page.at_css("#account_name")["value"]).to eq("Laura Gil")
          expect(coach.reload.valid_password?("password123")).to be(true)

          get path
          expect(response).to have_http_status(:ok)
        end
      end
    end

    it "answers 400 to malformed parameters, changing nothing" do
      [ {}, { account: "x" }, { account: [ "x" ] }, { account: { name: { a: "x" } } } ].each do |params|
        patch path, params: params
        expect(response).to have_http_status(:bad_request), params.inspect
      end
      [ {}, { account_password: "x" }, { account_password: { password: [ "x" ] } } ].each do |params|
        patch password_path, params: params
        expect(response).to have_http_status(:bad_request), params.inspect
      end
      expect(coach.reload.name).to eq("Laura Gil")
    end

    describe "privacy" do
      it "shows the consent date, the policy, the export and how to close the account" do
        coach.update!(consented_at: Time.zone.local(2026, 12, 18, 10))

        get path

        privacy = page.at_css("section[aria-labelledby=account-privacy-title]")
        expect(privacy.text).to include("18 de diciembre de 2026", I18n.t("backoffice.panel.account.privacy.close_body"))
        expect(privacy.at_css("a[target=_blank]")["href"]).to eq(LegalHelper::DEFAULT_PRIVACY_POLICY_URL)
        expect(privacy.at_css("a[href='/admin/panel/account/export']")["data-turbo"]).to eq("false")
      end

      it "says so when there is no consent date" do
        get path

        expect(page.at_css("section[aria-labelledby=account-privacy-title] dd").text).to eq("No consta")
      end

      it "downloads their data, uncached and without secrets" do
        create(:user, email: "ajena@club.test")

        get "/admin/panel/account/export"

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("application/json")
        expect(response.headers["Content-Disposition"])
          .to match(/\Aattachment; filename="nutriforma-mis-datos-\d{4}-\d{2}-\d{2}\.json"/)
        expect(response.headers["Cache-Control"]).to include("no-store")
        expect(response.parsed_body.dig("user", "email")).to eq("laura@club.test")
        expect(response.parsed_body.dig("memberships", 0, "organization_name")).to eq("Club Norte")
        expect(response.body).not_to include(coach.encrypted_password, coach.jti, "encrypted_password", "ajena@club.test")
      end
    end
  end

  def every_route
    [
      [ :get, path, {} ], [ :get, "/admin/panel/account/export", {} ],
      [ :patch, path, { account: { name: "Cambiado", email: "cambiado@club.test", current_password: "password123" } } ],
      [ :patch, password_path, { account_password: { current_password: "password123", password: "nueva-clave",
                                                     password_confirmation: "nueva-clave" } } ]
    ]
  end

  it "sends anonymous visitors to the sign-in" do
    every_route.each do |verb, url, params|
      public_send(verb, url, params: params)
      expect(response).to redirect_to("/admin/sign_in"), "#{verb} #{url}"
    end
  end

  it "takes an app token (JWT) for an anonymous visitor: a member's and an athlete's" do
    create(:membership, :owner, organization: organization, user: coach)

    [ coach, create(:user) ].each do |user|
      before = user.reload.attributes
      every_route.each do |verb, url, params|
        public_send(verb, url, params: params, headers: auth_header_for(user))
        expect(response).to redirect_to("/admin/sign_in"), "#{verb} #{url}"
      end
      expect(user.reload.attributes).to eq(before)
    end
  end

  it "signs out from every route whoever lost their last organization, changing nothing" do
    create(:membership, :owner, organization: organization)
    membership = create(:membership, organization: organization, user: coach)
    sign_in_coach(coach)
    membership.destroy!
    before = coach.reload.attributes

    every_route.each do |verb, url, params|
      public_send(verb, url, params: params)
      expect(response).to redirect_to("/admin/sign_in"), "#{verb} #{url}"
    end
    expect(coach.reload.attributes).to eq(before)
  end

  context "with forgery protection on" do
    before do
      create(:membership, :owner, organization: organization, user: coach)
      sign_in_coach(coach)
      ActionController::Base.allow_forgery_protection = true
    end

    after { ActionController::Base.allow_forgery_protection = false }

    def authenticity_token(action)
      page.at_css("form[action='#{action}'] input[name=authenticity_token]")["value"]
    end

    it "refuses both forms without the authenticity token, changing nothing" do
      before = coach.reload.attributes

      every_route.reject { |verb, _, _| verb == :get }.each do |verb, url, params|
        public_send(verb, url, params: params)
        expect(response).to have_http_status(:unprocessable_content), "#{verb} #{url}"
      end
      expect(coach.reload.attributes).to eq(before)
    end

    it "accepts both forms as sent by the page, also after the session is renewed" do
      get path
      old_token = authenticity_token(password_path)
      password = { current_password: "password123", password: "nueva-clave", password_confirmation: "nueva-clave" }
      patch password_path, params: { authenticity_token: old_token, account_password: password }
      expect(response).to redirect_to(path)

      details = { account: { name: "Laura Nueva", email: coach.email } }
      patch path, params: { authenticity_token: old_token, **details }
      expect(response).to have_http_status(:unprocessable_content)
      get path
      patch path, params: { authenticity_token: authenticity_token(path), **details }
      expect(response).to redirect_to(path)
      expect(coach.reload.name).to eq("Laura Nueva")
    end
  end

  context "when signed in as staff" do
    let(:admin) { create(:admin, name: "Sara Staff") }

    before { sign_in admin, scope: :admin }

    it "goes back to the staff side without support mode" do
      every_route.each do |verb, url, params|
        public_send(verb, url, params: params)
        expect(response).to redirect_to("/admin"), "#{verb} #{url}"
      end
    end

    it "goes to the panel home in support mode, changing and auditing nothing" do
      create(:membership, :owner, organization: organization, user: coach)
      post "/admin/organizations/#{organization.id}/support"

      every_route.each do |verb, url, params|
        expect { public_send(verb, url, params: params) }.not_to change(SupportEvent, :count)
        expect(response).to redirect_to("/admin/panel"), "#{verb} #{url}"
      end
      expect(coach.reload).to have_attributes(name: "Laura Gil", email: "laura@club.test")
      expect(admin.reload.name).to eq("Sara Staff")
    end

    it "has no link to the page in support mode" do
      post "/admin/organizations/#{organization.id}/support"
      get "/admin/panel"

      expect(page.css("a[href='#{path}']")).to be_empty
      expect(page.css("nav").text).to include("Sara Staff", I18n.t("backoffice.support.account_role"))
    end
  end

  # The test env uses a null store, captured when the class loads: send its
  # counter to a real one.
  {
    "password" => Backoffice::Panel::AccountPasswordsController,
    "details" => Backoffice::Panel::AccountsController
  }.each do |form, controller|
    it "limits the attempts of the #{form} form per account, also with the right password" do
      store = ActiveSupport::Cache::MemoryStore.new
      allow(controller.cache_store).to receive(:increment) { |*args, **options| store.increment(*args, **options) }
      create(:membership, organization: organization, user: coach)
      sign_in_coach(coach)
      submit = lambda do |current|
        form == "password" ? change_password(current_password: current) : update_account(email: "nuevo@club.test", current_password: current)
      end

      freeze_time do
        20.times { submit.call("equivocada") }
        expect(response).to have_http_status(:unprocessable_content)

        expect { submit.call("password123") }.not_to(change { coach.reload.attributes })
        expect(response).to redirect_to(path)
        follow_redirect!
        expect(response.body).to include(I18n.t("backoffice.panel.account.too_many_updates"))
      end

      travel(61.minutes) { expect { submit.call("password123") }.to(change { coach.reload.attributes }) }
    end
  end
end
