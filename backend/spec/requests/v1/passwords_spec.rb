# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Auth passwords", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create(:user, email: "ana@test.com", password: "oldpass123") }
  let(:token_error) { I18n.t("activerecord.errors.models.user.attributes.base.invalid_reset_token") }

  before { ActionMailer::Base.deliveries.clear }

  def request_reset(email)
    post "/v1/auth/password", params: { user: { email: email } }, as: :json
  end

  def reset(token, password)
    put "/v1/auth/password", params: { user: { reset_password_token: token, password: password } }, as: :json
  end

  def login(password)
    post "/v1/auth/login", params: { user: { email: user.email, password: password } }, as: :json
    response.status
  end

  # The token as the user gets it: from the link in the email.
  def emailed_token
    perform_enqueued_jobs { request_reset(user.email) }
    link = ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{http\S+/reset-password\?\S+}]
    Rack::Utils.parse_query(URI(link).query).fetch("token")
  end

  it "goes from the request to signing in with the new password only" do
    reset(emailed_token, "newpass123")

    expect(response).to have_http_status(:no_content)
    expect(response.body).to be_empty
    expect(response.headers["Authorization"]).to be_nil
    expect(login("newpass123")).to eq(200)
    expect(login("oldpass123")).to eq(401)
  end

  it "keeps the email, the token and the passwords out of the logs at production's level" do
    output = StringIO.new
    logger = ActiveSupport::TaggedLogging.new(Logger.new(output, level: :info))
    token = nil
    with_logger(logger) do
      token = emailed_token
      reset(token, "abc")
      reset(token, "newpass123")
    end

    expect(response).to have_http_status(:no_content)
    expect(output.string).to include("PasswordsController#create", "PasswordsController#update", "PasswordResetEmailJob")
    [ user.email, token, "newpass123" ].each { |secret| expect(output.string).not_to include(secret) }
  end

  # Every framework part keeps its own reference to the logger.
  def with_logger(logger)
    owners = [ Rails, ActionController::Base, ActionController::API, ActionMailer::Base, ActiveJob::Base, ActiveRecord::Base ]
    previous = owners.map(&:logger)
    owners.each { |owner| owner.logger = logger }
    yield
  ensure
    owners.zip(previous) { |owner, old| owner.logger = old }
  end

  describe "POST /v1/auth/password" do
    let(:neutral_body) { { "message" => I18n.t("password_reset.requested") } }

    it "answers the same for known, unknown, blank, malformed and non-scalar emails" do
      [ "ana@test.com", "nobody@test.com", "", "   ", nil, "not-an-email", "a\u0000b@test.com", "#{'a' * 300}@test.com",
        42, [ "ana@test.com" ], { "x" => "y" } ].each do |email|
        request_reset(email)

        expect([ response.status, response.parsed_body ]).to eq([ 202, neutral_body ]), "for #{email.inspect}"
      end
    end

    it "answers the same when `user` is missing or not an object" do
      [ {}, { user: nil }, { user: "ana@test.com" }, { user: [ "ana@test.com" ] }, { email: "ana@test.com" } ].each do |body|
        expect { post "/v1/auth/password", params: body, as: :json }.not_to have_enqueued_job

        expect([ response.status, response.parsed_body ]).to eq([ 202, neutral_body ]), "for #{body.inspect}"
      end
    end

    it "enqueues the same job whether or not the account exists, without creating the token" do
      %w[ana@test.com nobody@test.com].each do |email|
        expect { request_reset(email) }.to have_enqueued_job(PasswordResetEmailJob).with(email).exactly(:once)
      end
      expect(user.reload.reset_password_token).to be_nil
    end

    it "ignores the spaces around the email" do
      expect { request_reset("  ana@test.com ") }.to have_enqueued_job(PasswordResetEmailJob).with("ana@test.com")
    end

    it "does not enqueue an email that cannot be delivered" do
      [ "", "not-an-email", "a\u0000b@test.com", "#{'a' * 300}@test.com" ].each do |email|
        expect { request_reset(email) }.not_to have_enqueued_job
      end
    end

    describe "rate limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      # The test env uses a null store, captured when the class loads: send its
      # counter to a real one.
      before do
        allow(V1::Auth::PasswordsController.cache_store).to receive(:increment) do |*args, **options|
          store.increment(*args, **options)
        end
      end

      def request_from(ip)
        post "/v1/auth/password", params: { user: { email: "ana@test.com" } }, as: :json, env: { "REMOTE_ADDR" => ip }
        response.status
      end

      it "returns 429 with an i18n error from the 11th request of an IP, for one hour" do
        freeze_time do
          expect(Array.new(10) { request_from("203.0.113.1") }).to all(eq(202))

          expect { request_from("203.0.113.1") }.not_to have_enqueued_job
          expect(response).to have_http_status(:too_many_requests)
          expect(response.parsed_body).to eq("error" => I18n.t("password_reset.too_many_requests"))
          expect(request_from("203.0.113.2")).to eq(202)
        end

        travel(61.minutes) { expect(request_from("203.0.113.1")).to eq(202) }
      end

      it "does not limit setting the new password" do
        12.times { reset("wrong", "newpass123") }

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe "PUT /v1/auth/password" do
    def expect_error(message)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq("error" => message)
    end

    it "gives one message for a wrong, missing, blank or non-scalar token" do
      [ "wrong", nil, "", { "x" => "y" }, [ "wrong" ] ].each do |token|
        reset(token, "newpass123")

        expect_error(token_error)
      end
    end

    it "rejects a body without the `user` object" do
      [ {}, { user: "x" }, { user: [ 1 ] } ].each do |body|
        put "/v1/auth/password", params: body, as: :json

        expect_error(token_error)
      end
    end

    it "rejects a reused token" do
      token = emailed_token
      reset(token, "newpass123")
      reset(token, "another123")

      expect_error(token_error)
      expect(login("newpass123")).to eq(200)
    end

    it "rejects the first link once a second one is sent" do
      first = emailed_token
      second = travel(PasswordResetEmailJob::COOLDOWN + 1.second) { emailed_token }

      reset(first, "newpass123")
      expect_error(token_error)

      reset(second, "newpass123")
      expect(response).to have_http_status(:no_content)
    end

    it "rejects an expired token" do
      token = emailed_token

      travel(User.reset_password_within + 1.minute) { reset(token, "newpass123") }

      expect_error(token_error)
      expect(login("oldpass123")).to eq(200)
    end

    it "explains an invalid password in Spanish and keeps the token usable" do
      token = emailed_token

      { "abc" => "es demasiado corto (6 caracteres mínimo)", "a" * 129 => "es demasiado largo (128 caracteres máximo)",
        "" => "no puede estar en blanco", "      " => "no puede estar en blanco",
        nil => "no puede estar en blanco", "new\u0000pass123" => "no es válido" }.each do |password, message|
        reset(token, password)

        expect_error("#{User.human_attribute_name(:password)} #{message}")
      end
      expect(login("oldpass123")).to eq(200)

      reset(token, "newpass123")
      expect(response).to have_http_status(:no_content)
    end

    it "rejects the JWTs issued before the reset" do
      headers = auth_header_for(user)
      get "/v1/users/me", headers: headers, as: :json
      expect(response).to have_http_status(:ok)

      reset(emailed_token, "newpass123")

      get "/v1/users/me", headers: headers, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it "closes an open coach panel session, and the new password opens it again" do
      create(:membership, :owner, user: user)
      sign_in_coach(user, password: "oldpass123")
      get "/admin/panel"
      expect(response).to have_http_status(:ok)

      reset(emailed_token, "newpass123")

      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")

      sign_in_coach(user, password: "newpass123")
      get "/admin/panel"
      expect(response).to have_http_status(:ok)
    end
  end

  it "routes only POST and PUT, and none of Devise's HTML forms" do
    routes = Rails.application.routes.routes.select { |route| route.path.spec.to_s.start_with?("/v1/auth/password") }

    expect(routes.map { |route| [ route.verb, route.path.spec.to_s ] })
      .to contain_exactly([ "POST", "/v1/auth/password(.:format)" ], [ "PUT", "/v1/auth/password(.:format)" ])
  end
end
