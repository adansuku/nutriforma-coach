# frozen_string_literal: true

require "rails_helper"

# Asking for the recovery link on /admin (NUTRI-103): one answer for everybody.
# The staff's own pages are in password_spec.rb.
RSpec.describe "Admin password recovery request", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:deliveries) { ActionMailer::Base.deliveries }
  let(:notice) { I18n.t("password_reset.panel_requested") }

  before { deliveries.clear }

  def ask(email)
    post "/admin/password", params: { admin: { email: email } }
  end

  def answer
    [ response.status, response.location, response.body, flash.to_h ]
  end

  it "answers the same for staff, members, athletes, unknown and malformed emails; only the first two get an email" do
    create(:admin, email: "staff@test.com")
    create(:membership, user: create(:user, :coach, email: "member@test.com"))
    create(:user, email: "athlete@test.com")

    emails = [ "staff@test.com", "member@test.com", "athlete@test.com", "nobody@test.com", "", "   ", "nope",
               "a\u0000b@test.com", "#{'a' * 300}@test.com", [ "staff@test.com" ], { "x" => "y" } ]
    answers = perform_enqueued_jobs { emails.map { |email| ask(email) && answer } }

    expect(answers.uniq.size).to eq(1)
    status, location, _body, flash = answers.first
    expect([ status, location ]).to eq([ 303, "http://www.example.com/admin/sign_in" ])
    expect(flash).to eq("notice" => notice)
    expect(deliveries.flat_map(&:to)).to eq(%w[staff@test.com member@test.com])
  end

  it "answers the same when `admin` is missing or not an object" do
    [ {}, { admin: "" }, { admin: "staff@test.com" }, { admin: [ "staff@test.com" ] }, { email: "staff@test.com" } ].each do |params|
      expect { post "/admin/password", params: params }.not_to have_enqueued_job

      expect([ response.status, flash[:notice] ]).to eq([ 303, notice ]), "for #{params.inspect}"
    end
  end

  it "enqueues the same job whether or not the account exists, and creates no token" do
    admin = create(:admin, email: "staff@test.com")

    [ " staff@test.com ", "nobody@test.com" ].each do |email|
      expect { ask(email) }.to have_enqueued_job(BackofficePasswordResetEmailJob).with(email.strip).exactly(:once)
    end
    expect(admin.reload.reset_password_token).to be_nil
  end

  it "shows the notice also to a coach who is signed in, whom the sign-in page sends to the panel" do
    coach = create(:membership, :owner).user
    sign_in_coach(coach)

    ask(coach.email)
    expect(response).to redirect_to("/admin/sign_in")
    follow_redirect!
    expect(response).to redirect_to("/admin/panel")
    follow_redirect!

    expect(response.body).to include(notice)
  end

  it "sends signed-in staff to the dashboard, whatever the email, and enqueues nothing" do
    create(:admin, email: "staff@test.com")
    sign_in create(:admin), scope: :admin

    answers = %w[staff@test.com nobody@test.com].map do |email|
      expect { ask(email) }.not_to have_enqueued_job
      answer
    end

    expect(response).to redirect_to("/admin")
    expect(answers.uniq.size).to eq(1)
  end

  context "with forgery protection on" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "needs the authenticity token of its form" do
      expect { ask("staff@test.com") }.not_to have_enqueued_job
      expect(response).to have_http_status(:unprocessable_content)

      get "/admin/password/new"
      form = Nokogiri::HTML(response.body).at("main form")
      expect do
        post form["action"], params: { authenticity_token: form.at("input[name=authenticity_token]")["value"],
                                       admin: { email: "staff@test.com" } }
      end.to have_enqueued_job(BackofficePasswordResetEmailJob)
      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "rate limit" do
    let(:store) { ActiveSupport::Cache::MemoryStore.new }

    # The test env uses a null store, captured when the class loads: send its
    # counter to a real one.
    before do
      allow(Admins::PasswordsController.cache_store).to receive(:increment) do |*args, **options|
        store.increment(*args, **options)
      end
    end

    def ask_from(ip, params = { admin: { email: "ana@test.com" } })
      post "/admin/password", params: params, env: { "REMOTE_ADDR" => ip }
      response.status
    end

    it "shows the form again with 429 from the 11th request of an IP, for one hour" do
      freeze_time do
        expect(Array.new(10) { ask_from("203.0.113.1") }).to all(eq(303))

        expect { ask_from("203.0.113.1") }.not_to have_enqueued_job
        expect(response).to have_http_status(:too_many_requests)
        page = Nokogiri::HTML(response.body)
        expect(page.text).to include(I18n.t("password_reset.too_many_requests"))
        expect(page.at("input[name='admin[email]']")["value"]).to eq("ana@test.com")
        expect(ask_from("203.0.113.1", { admin: "x" })).to eq(429)
        expect(ask_from("203.0.113.2")).to eq(303)
      end

      travel(61.minutes) { expect(ask_from("203.0.113.1")).to eq(303) }
    end

    it "does not limit opening the form" do
      11.times { ask_from("203.0.113.1") }

      get "/admin/password/new", env: { "REMOTE_ADDR" => "203.0.113.1" }

      expect(response).to have_http_status(:ok)
    end
  end
end
