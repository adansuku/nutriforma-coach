# frozen_string_literal: true

require "rails_helper"

# Permission boundaries of every coach panel route (NUTRI-073 test audit):
# who reaches each action at all, which organization it acts on, and that a
# refused request never changes data.
RSpec.describe "Coach panel access boundaries", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:user, :coach, name: "Olga Ruiz") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization, user: owner, created_at: 2.days.ago) }
  let!(:member) { create(:membership, :assistant, organization: organization) }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: owner) }
  let!(:invitation) { create(:invitation, organization: organization) }

  # Every panel route, as its form sends it.
  def panel_requests
    [
      [ :get, "/admin/panel", {} ],
      [ :get, "/admin/panel/clients", {} ],
      [ :get, "/admin/panel/clients/new", {} ],
      [ :post, "/admin/panel/clients", { client: { email: "nueva@club.test" } } ],
      [ :get, "/admin/panel/clients/#{link.id}", {} ],
      [ :post, "/admin/panel/clients/#{link.id}/archive", {} ],
      [ :get, "/admin/panel/settings", {} ],
      [ :patch, "/admin/panel/memberships/#{member.id}", { membership: { role: "coach" } } ],
      [ :delete, "/admin/panel/memberships/#{member.id}", {} ],
      [ :post, "/admin/panel/invitations", { invitation: { email: "x@club.test", role: "coach" } } ],
      [ :delete, "/admin/panel/invitations/#{invitation.id}", {} ],
      [ :patch, "/admin/panel/organization", { organization_id: organization.id } ],
      [ :get, "/admin/panel/calendar", {} ]
    ]
  end

  def data_snapshot
    {
      links: CoachClient.order(:id).map { |l| [ l.id, l.status ] },
      memberships: Membership.order(:id).pluck(:id, :role),
      invitations: Invitation.order(:id).map { |i| [ i.id, i.status ] }
    }
  end

  def page
    Nokogiri::HTML(response.body)
  end

  describe "who reaches the panel" do
    it "sends an anonymous visitor to the login from every route, changing nothing" do
      before = data_snapshot

      panel_requests.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin/sign_in"), "expected #{verb.upcase} #{path} to go to the login"
      end
      expect(data_snapshot).to eq(before)
    end

    it "sends a staff-only session to the staff dashboard from every route, changing nothing" do
      sign_in create(:admin), scope: :admin
      before = data_snapshot

      panel_requests.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin"), "expected #{verb.upcase} #{path} to go to /admin"
      end
      expect(data_snapshot).to eq(before)
    end

    it "renews the session id when a member signs in (no session fixation)" do
      ActionController::Base.allow_forgery_protection = true
      get "/admin/sign_in" # The CSRF token starts a session.
      token = page.at_css("input[name=authenticity_token]")["value"]
      anonymous_id = session.id.to_s

      post "/admin/sign_in", params: { authenticity_token: token, admin: { email: owner.email, password: "password123" } }
      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(session.id.to_s).to be_present
      expect(session.id.to_s).not_to eq(anonymous_id)
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "never opens a coach session on top of a staff one (the scopes never coexist)" do
      sign_in create(:admin), scope: :admin

      post "/admin/sign_in", params: { admin: { email: owner.email, password: "password123" } }
      expect(response).to redirect_to("/admin")

      get "/admin/panel"
      expect(response).to redirect_to("/admin")
    end
  end

  describe "the coach web session and the API" do
    it "never authenticates the organization endpoints of /v1" do
      sign_in_coach(owner)

      [ "/v1/organizations", "/v1/organizations/#{organization.id}",
        "/v1/organizations/#{organization.id}/dashboard" ].each do |path|
        get path, as: :json
        expect(response).to have_http_status(:unauthorized), "expected #{path} to be 401"
      end
    end
  end

  describe "the active organization drives every screen" do
    let(:other_org) { create(:organization, name: "Centro Sur") }
    let!(:other_membership) do
      create(:membership, :assistant, organization: other_org, user: owner, created_at: 1.day.ago)
    end
    let!(:own_client) { client_with_checkin(organization, "Ana Norte", coach: owner) }
    let!(:assigned_client) { client_with_checkin(other_org, "Sara Sur") }
    let!(:unassigned_client) { client_with_checkin(other_org, "Tomás Sur") }
    let!(:other_org_colleague) do
      create(:membership, organization: other_org, user: create(:user, :coach, email: "colega@sur.test"))
    end

    # An active client with a check-in today, so the home lists them.
    def client_with_checkin(org, name, coach: create(:user, :coach))
      link = create(:coach_client, :active, organization: org, coach: coach, client: create(:user, name: name),
                                            accepted_at: 2.days.ago)
      create(:checkin, user: link.client, date: Time.zone.today, week: 1)
      link
    end

    before do
      create(:coach_client_assistant, coach_client: assigned_client, assistant: owner)
      sign_in_coach(owner)
      patch "/admin/panel/organization", params: { organization_id: other_org.id }
    end

    it "shows the home and the clients of the active organization only, within the role's reach" do
      get "/admin/panel"
      expect(response.body).to include("Centro Sur", "Sara Sur")
      expect(response.body).not_to include("Ana Norte", "Tomás Sur")

      get "/admin/panel/clients"
      names = page.css("turbo-frame#clients_list li").map(&:text).join(" ")
      expect(names).to include("Sara Sur")
      expect(names).not_to include("Ana Norte", "Tomás Sur")
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_empty # assistant in Centro Sur
    end

    it "applies the role held in the active organization (assistant there, owner elsewhere)" do
      before = data_snapshot

      get "/admin/panel/clients/new"
      expect(response).to have_http_status(:forbidden)
      post "/admin/panel/clients", params: { client: { email: "nueva@club.test" } }
      expect(response).to have_http_status(:forbidden)
      post "/admin/panel/invitations", params: { invitation: { email: "x@club.test", role: "coach" } }
      expect(response).to have_http_status(:forbidden)

      get "/admin/panel/settings"
      expect(response.body).to include("colega@sur.test", I18n.t("backoffice.panel.settings.read_only"))
      expect(page.css("#backoffice-main form")).to be_empty
      expect(data_snapshot).to eq(before)
    end

    it "answers 404 for every record of the previous organization, changing nothing" do
      before = data_snapshot

      get "/admin/panel/clients/#{own_client.id}"
      expect(response).to have_http_status(:not_found)
      post "/admin/panel/clients/#{own_client.id}/archive"
      expect(response).to have_http_status(:not_found)
      patch "/admin/panel/memberships/#{member.id}", params: { membership: { role: "coach" } }
      expect(response).to have_http_status(:not_found)
      delete "/admin/panel/memberships/#{member.id}"
      expect(response).to have_http_status(:not_found)
      delete "/admin/panel/invitations/#{invitation.id}"
      expect(response).to have_http_status(:not_found)

      expect(data_snapshot).to eq(before)
    end

    it "gives the owner screens back after switching back" do
      patch "/admin/panel/organization", params: { organization_id: organization.id }

      get "/admin/panel/clients/#{own_client.id}"
      expect(response).to have_http_status(:ok)
      get "/admin/panel/clients/new"
      expect(response).to have_http_status(:ok)
      get "/admin/panel/settings"
      expect(page.at_css("form[action='/admin/panel/invitations']")).to be_present
    end

    it "falls back to the oldest membership, with its role, when the active one is removed" do
      other_membership.destroy!

      get "/admin/panel/clients"
      expect(response.body).to include("Ana Norte")
      expect(response.body).not_to include("Sara Sur")
      get "/admin/panel/clients/new"
      expect(response).to have_http_status(:ok)
      get "/admin/panel/settings"
      expect(page.at_css("form[action='/admin/panel/invitations']")).to be_present
    end
  end

  describe "user data in the pages" do
    let(:payload) { %(<img src=x onerror="alert(1)">) }

    it "is always escaped (names, emails, organization)" do
      organization.update!(name: "Club #{payload}")
      owner.update!(name: "Olga #{payload}")
      create(:coach_client, :active, organization: organization, coach: owner,
                                     client: create(:user, name: "Ana #{payload}"))
      invited = create(:coach_client, organization: organization, coach: owner, email: "nuevo@club.test")
      sign_in_coach(owner)

      [ "/admin/panel", "/admin/panel/clients", "/admin/panel/clients/#{invited.id}",
        "/admin/panel/clients/#{CoachClient.find_by!(client: User.find_by!(name: "Ana #{payload}")).id}",
        "/admin/panel/settings", "/admin/panel/calendar" ].each do |path|
        get path
        expect(response).to have_http_status(:ok), "expected #{path} to be 200"
        expect(response.body).not_to include(payload), "expected #{path} to escape user data"
        expect(page.css("img[onerror]")).to be_empty
      end
    end
  end

  describe "CSRF protection" do
    around do |example|
      previous = ActionController::Base.allow_forgery_protection
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = previous
    end

    it "rejects every state-changing panel request without the authenticity token, changing nothing" do
      sign_in_coach(owner)
      ActionController::Base.allow_forgery_protection = true
      before = data_snapshot

      panel_requests.reject { |verb, _, _| verb == :get }.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to have_http_status(:unprocessable_content), "expected #{verb.upcase} #{path} to be refused"
      end
      expect(data_snapshot).to eq(before)
    end
  end

  describe "malformed parameters" do
    before { sign_in_coach(owner) }

    it "answers 400, not a server error, when a form's fields are not a hash" do
      before = data_snapshot

      post "/admin/panel/clients", params: { client: "x" }
      expect(response).to have_http_status(:bad_request)
      post "/admin/panel/invitations", params: { invitation: "x" }
      expect(response).to have_http_status(:bad_request)
      patch "/admin/panel/memberships/#{member.id}", params: { membership: "x" }
      expect(response).to have_http_status(:bad_request)
      patch "/admin/panel/organization", params: { organization_id: [ organization.id ] }
      expect(response).to have_http_status(:bad_request)

      expect(data_snapshot).to eq(before)
    end
  end
end
