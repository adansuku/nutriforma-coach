# frozen_string_literal: true

require "rails_helper"

# The page where an organization member sets a new password (NUTRI-103).
RSpec.describe "New password of an organization member", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:coach) do
    create(:membership, :owner, user: create(:user, :coach, email: "ana@test.com", password: "oldpass123")).user
  end
  let(:page) { Nokogiri::HTML(response.body) }

  before { ActionMailer::Base.deliveries.clear }

  # The link as the member gets it: from the email.
  def emailed_link
    perform_enqueued_jobs { post "/admin/password", params: { admin: { email: coach.email } } }
    ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{http\S+/admin/reset_password\?\S+}]
  end

  def emailed_token
    Rack::Utils.parse_query(URI(emailed_link).query).fetch("token")
  end

  def reset(token, password = "newpass123", confirmation = password)
    put "/admin/reset_password", params: {
      reset_password: { token: token, password: password, password_confirmation: confirmation }
    }
  end

  def sign_in_with(password)
    post "/admin/sign_in", params: { admin: { email: coach.email, password: password } }
    response.status
  end

  def expect_unusable
    expect(response).to have_http_status(:gone)
    expect(page.at("main").text).to include(I18n.t("backoffice.auth.reset_password.unusable.title"))
    expect(page.at("main a")["href"]).to eq("/admin/password/new")
    expect(page.at("main form")).to be_nil
  end

  it "goes from the request to signing in with the new password only" do
    get URI(emailed_link).request_uri
    expect(response).to have_http_status(:ok)
    expect(page.at("main").text).not_to match(/token/i)
    expect(page.at("form input[name='_method']")["value"]).to eq("put")

    # What the browser really sends: the form is a POST with `_method=put`.
    post page.at("form")["action"], params: {
      _method: "put",
      reset_password: { token: page.at("#reset_password_token")["value"],
                        password: "newpass123", password_confirmation: "newpass123" }
    }

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to("/admin/sign_in")
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("backoffice.auth.reset_password.updated"))
    expect(sign_in_with("oldpass123")).to eq(422)
    expect(sign_in_with("newpass123")).to eq(303)
    expect(response).to redirect_to("/admin/panel")
  end

  it "opens the page as many times as needed: only the form uses the token" do
    link = URI(emailed_link).request_uri

    2.times do
      get link
      expect(response).to have_http_status(:ok)
    end
  end

  describe "an unusable link" do
    it "is a missing, blank, unknown or malformed token" do
      [ {}, { token: "" }, { token: "wrong" }, { token: [ "x" ] }, { token: { x: "y" } } ].each do |params|
        get "/admin/reset_password", params: params
        expect(response).to have_http_status(:gone), "for #{params.inspect}"
      end
      expect_unusable
    end

    it "is a form without a valid token or without the expected object" do
      [ {}, { reset_password: "x" }, { reset_password: [ "x" ] }, { reset_password: { password: "newpass123" } } ].each do |params|
        put "/admin/reset_password", params: params
        expect(response).to have_http_status(:gone), "for #{params.inspect}"
      end
      expect_unusable
    end

    it "is an expired token" do
      token = emailed_token

      travel(User.reset_password_within + 1.minute) do
        get "/admin/reset_password", params: { token: token }
        expect(response).to have_http_status(:gone)
        reset(token)
        expect_unusable
      end
      expect(coach.reload.valid_password?("oldpass123")).to be(true)
    end

    it "is a used token" do
      token = emailed_token
      reset(token)
      reset(token, "another123")

      expect_unusable
      expect(coach.reload.valid_password?("newpass123")).to be(true)
    end
  end

  describe "a refused password" do
    it "shows the error on its field and keeps the token usable" do
      token = emailed_token

      reset(token, "abc")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#form-errors").text.squish).to eq("La contraseña es demasiado corta (6 caracteres mínimo)")
      expect(page.at("#reset_password_password").to_h)
        .to include("aria-invalid" => "true", "aria-describedby" => "password-hint form-errors")
      expect(page.css("input[type=password]").pluck("value")).to all(be_nil)

      reset(page.at("#reset_password_token")["value"])
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "shows a different confirmation on the confirmation field" do
      reset(emailed_token, "newpass123", "other123")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#form-errors").text.squish).to eq("La contraseña repetida no coincide")
      expect(page.css("input[aria-invalid=true]").pluck("id")).to eq(%w[reset_password_password_confirmation])
      expect(coach.reload.valid_password?("oldpass123")).to be(true)
    end

    it "answers 422, not an error page, to a null byte" do
      reset(emailed_token, "new\u0000pass123")

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "with a session open" do
    it "closes the coach's sessions, on this browser and on the others" do
      token = emailed_token
      sign_in_coach(coach, password: "oldpass123")
      other_browser = open_session
      other_browser.post "/admin/sign_in", params: { admin: { email: coach.email, password: "oldpass123" } }

      get "/admin/reset_password", params: { token: token }
      expect(response).to have_http_status(:ok)
      reset(token)
      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("backoffice.auth.reset_password.updated"))
      [ self, other_browser ].each do |browser|
        browser.get "/admin/panel"
        expect(browser.response.location).to end_with("/admin/sign_in")
      end
    end

    it "rejects the JWTs issued before" do
      headers = auth_header_for(coach)
      reset(emailed_token)

      get "/v1/users/me", headers: headers, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "signs another coach out, so the sign-in page shows up" do
      token = emailed_token
      sign_in_coach(create(:membership, :owner).user)

      reset(token)
      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("backoffice.auth.reset_password.updated"))
    end

    it "signs staff out, recording the support exit" do
      token = emailed_token
      admin = create(:admin)
      sign_in admin, scope: :admin
      post "/admin/organizations/#{coach.organizations.sole.id}/support"

      expect { reset(token) }.to change { SupportEvent.where(action: "exit", admin: admin).count }.by(1)
      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("backoffice.auth.reset_password.updated"))
    end

    it "keeps the session when the password is refused" do
      token = emailed_token
      sign_in_coach(coach, password: "oldpass123")

      reset(token, "abc")

      get "/admin/panel"
      expect(response).to have_http_status(:ok)
    end
  end

  it "keeps the token out of the logs and of the Referer" do
    output = StringIO.new
    previous = Rails.logger
    token = emailed_token
    begin
      loggers = [ Rails, ActionController::Base, ActionMailer::Base, ActiveJob::Base, ActiveRecord::Base ]
      loggers.each { |owner| owner.logger = ActiveSupport::TaggedLogging.new(Logger.new(output, level: :info)) }
      get "/admin/reset_password", params: { token: token }
      expect(response.headers["Referrer-Policy"]).to eq("strict-origin")
      reset(token, "abc")
      reset(token)
    ensure
      loggers.each { |owner| owner.logger = previous }
    end

    expect(output.string).to include("MemberPasswordsController#edit", "MemberPasswordsController#update")
    expect(output.string).not_to include(token)
    expect(output.string).not_to include("newpass123")
  end

  context "with forgery protection on" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "rejects the form without the authenticity token" do
      reset(coach.send(:set_reset_password_token))

      expect(response).to have_http_status(:unprocessable_content)
      expect(coach.reload.valid_password?("oldpass123")).to be(true)
    end
  end
end
