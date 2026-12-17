# frozen_string_literal: true

require "rails_helper"

# The backoffice's own error pages (NUTRI-102).
RSpec.describe "Error pages in the backoffice", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:other) { create(:organization, name: "Club Ajeno") }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:admin) { create(:admin) }
  let(:missing_id) { "00000000-0000-4000-8000-000000000000" }

  def page
    Nokogiri::HTML(response.body)
  end

  def nav_links
    page.css("nav a").pluck("href")
  end

  def home_link
    page.at_css("main a.btn-primary")&.[]("href")
  end

  def expect_not_found_page(home:)
    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq("text/html")
    expect(page.at_css("main h1").text).to eq(I18n.t("backoffice.not_found.title"))
    expect(home_link).to eq(home)
    expect(response.body).not_to include("RecordNotFound", "SELECT", "Routing Error")
  end

  def expect_panel_not_found
    expect_not_found_page(home: "/admin/panel")
    expect(nav_links).to include("/admin/panel/clients")
  end

  def expect_staff_not_found
    expect_not_found_page(home: "/admin")
    expect(nav_links).to include("/admin/users")
    expect(nav_links).not_to include("/admin/panel/clients")
  end

  def enter_support
    create(:membership, :owner, organization: organization)
    sign_in admin, scope: :admin
    post "/admin/organizations/#{organization.id}/support"
  end

  describe "records out of reach in the coach panel" do
    it "shows the panel 404 for a client of another organization" do
      foreign = create(:coach_client, :active, organization: other,
                                               coach: create(:membership, organization: other, role: "coach").user)
      sign_in_coach(coach)

      get "/admin/panel/clients/#{foreign.id}"

      expect_panel_not_found
    end

    it "shows it to an assistant opening a client they are not assigned to" do
      link = create(:coach_client, :active, organization: organization, coach: coach)
      assistant = create(:membership, organization: organization, role: "assistant").user
      sign_in_coach(assistant)

      get "/admin/panel/clients/#{link.id}"

      expect_panel_not_found
    end

    it "answers HTML whatever the request accepts" do
      sign_in_coach(coach)

      get "/admin/panel/clients/#{missing_id}", headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect_panel_not_found
    end

    it "records no support event in support mode" do
      enter_support

      expect { post "/admin/panel/clients/#{missing_id}/archive" }.not_to change(SupportEvent, :count)
      expect_panel_not_found
    end
  end

  describe "records that don't exist on the staff side" do
    it "shows the staff 404" do
      sign_in admin, scope: :admin

      get "/admin/users/#{missing_id}"

      expect_staff_not_found
    end
  end

  describe "unknown URLs" do
    around do |example|
      previous = ActionController::Base.allow_forgery_protection
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = previous
    end

    let(:paths) { [ "/admin/nope", "/admin/panel/nope", "/admin/panel/clients/1/nope.json" ] }

    # Sign-in posts without a token, so protection is turned on afterwards.
    def expect_every_path(verbs: %i[get post put patch delete])
      ActionController::Base.allow_forgery_protection = true
      verbs.product(paths).each do |verb, path|
        public_send(verb, path)
        yield "#{verb} #{path}"
      end
    end

    it "shows the panel 404 to a coach" do
      sign_in_coach(coach)

      expect_every_path { expect_panel_not_found }
    end

    it "shows the staff 404 to staff, also under /admin/panel" do
      sign_in admin, scope: :admin

      expect_every_path { expect_staff_not_found }
    end

    it "shows the panel 404 under /admin/panel to staff in support mode, without events" do
      enter_support

      expect { get "/admin/panel/nope" }.not_to change(SupportEvent, :count)
      expect_panel_not_found
      expect { post "/admin/panel/nope" }.not_to change(SupportEvent, :count)
      expect_panel_not_found

      get "/admin/nope"
      expect_staff_not_found
    end

    it "shows the panel 404 to owners and assistants too" do
      %i[owner assistant].each do |role|
        sign_in_coach(create(:membership, role, organization: organization).user)

        get "/admin/nope"
        expect_panel_not_found
        get "/admin/panel/nope"
        expect_panel_not_found

        delete "/admin/sign_out"
      end
    end

    it "sends a user who lost every membership to the login" do
      user = coach
      sign_in_coach(user)
      user.memberships.destroy_all

      get "/admin/panel/nope"

      expect(response).to redirect_to("/admin/sign_in")
      expect(flash[:alert]).to eq(I18n.t("backoffice.panel.access.no_memberships"))
    end

    it "shows the staff 404 when the support organization has been deleted" do
      enter_support
      organization.destroy!

      expect { get "/admin/panel/nope" }.not_to change(SupportEvent, :count)
      expect_staff_not_found
    end

    it "sends signed-out visitors to the login" do
      expect_every_path do |request_line|
        expect(response).to redirect_to("/admin/sign_in"), "expected #{request_line} to redirect to the login"
      end
    end
  end

  describe "routing" do
    # Engines (Turbo, Active Storage) append their routes later, outside /admin.
    it "declares the catch-all after every other /admin route, so it can't swallow one" do
      admin_routes = Rails.application.routes.routes.to_a.select { |r| r.path.spec.to_s.start_with?("/admin") }
      catch_all, others = admin_routes.partition { |r| r.path.spec.to_s == "/admin/*path" }

      expect(others).not_to be_empty
      expect(catch_all.size).to eq(2)
      expect(admin_routes.last(2)).to match_array(catch_all)
    end
  end

  describe "with detailed exceptions off, as in production" do
    around do |example|
      env = Rails.application.env_config
      keys = %w[action_dispatch.show_detailed_exceptions action_dispatch.show_exceptions]
      previous = env.slice(*keys)
      env.merge!(keys.first => false, keys.last => :all)
      example.run
    ensure
      env.merge!(previous)
    end

    it "renders the static 500 page for an unhandled error" do
      sign_in admin, scope: :admin
      allow(Recipe).to receive(:global).and_raise(RuntimeError, "boom")

      get "/admin"

      expect(response).to have_http_status(:internal_server_error)
      expect(response.body).to eq(Rails.public_path.join("500.html").read)
      expect(response.body).to include("Algo ha fallado", "Nutriforma", 'href="/"')
    end

    it "renders the static 404 page outside /admin" do
      get "/nope"

      expect(response).to have_http_status(:not_found)
      expect(response.body).to eq(Rails.public_path.join("404.html").read)
    end

    it "leaves unknown API URLs out of the backoffice" do
      get "/v1/nope", as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq("application/json")
      expect(response.parsed_body).to include("status" => 404)
    end

    it "renders the static 422 page for a form without a valid token" do
      previous = ActionController::Base.allow_forgery_protection
      sign_in admin, scope: :admin
      ActionController::Base.allow_forgery_protection = true

      post "/admin/organizations/#{organization.id}/support"

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to eq(Rails.public_path.join("422.html").read)
    ensure
      ActionController::Base.allow_forgery_protection = previous
    end

    it "ships a static 422 page" do
      expect(Rails.public_path.join("422.html").read).to include('lang="es"', 'href="/"')
    end
  end
end
