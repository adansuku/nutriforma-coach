# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice organizations", type: :request do
  let(:organization) { create(:organization, name: "Club Atlético Norte") }
  let!(:owner) { create(:membership, :owner, organization: organization, user: create(:user, :coach, name: "Laura", email: "laura@test.com")) }
  let!(:assistant) { create(:membership, :assistant, organization: organization, user: create(:user, :coach, name: "Pablo")) }

  it "requires a signed-in admin" do
    get "/admin/organizations"

    expect(response).to redirect_to(new_admin_session_path)
  end

  context "when signed in as staff" do
    before { sign_in create(:admin, role: "operator"), scope: :admin }

    it "writes the invitation expiry as a long Spanish date (NUTRI-104)" do
      # Next year: an expired invitation is not listed, so a fixed date fails once it passes.
      year = Date.current.year + 1
      create(:invitation, organization: organization, expires_at: Time.zone.local(year, 12, 24, 0, 5))

      get "/admin/organizations/#{organization.id}"

      expect(response.body).to include("24 de diciembre de #{year}")
      expect(response.body).not_to include("24 de dic 00:05")
    end

    describe "GET /admin/organizations" do
      # NUTRI-104: the visually hidden column header is absolutely positioned;
      # unless the scroll box is its containing block it widens the page at 375 px.
      it "keeps the hidden column header inside the table's scroll box" do
        create(:organization)

        get "/admin/organizations"

        scroll_box = Nokogiri::HTML(response.body).at_css("table").parent
        expect(scroll_box["class"].split).to include("overflow-x-auto", "relative")
      end

      it "lists organizations with member count and owner email" do
        create(:organization, name: "Estudio Sur")

        get "/admin/organizations"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Club Atlético Norte", "Estudio Sur", "laura@test.com")
        row = response.body[/Club Atlético Norte.*?<\/tr>/m]
        expect(row).to include(">2<")
      end

      it "searches by name ignoring case and accents" do
        create(:organization, name: "Estudio Sur")

        get "/admin/organizations", params: { q: "atletico" }

        expect(response.body).to include("Club Atlético Norte")
        expect(response.body).not_to include("Estudio Sur")
      end

      it "shows an empty state when nothing matches" do
        get "/admin/organizations", params: { q: "zzz" }

        expect(response.body).to include("Ninguna organización coincide con «zzz»")
      end

      it "opens each organization's panel from its own row (NUTRI-075)" do
        get "/admin/organizations"

        row = Nokogiri::HTML(response.body).css("tbody tr").find { |tr| tr.text.include?("Club Atlético Norte") }
        form = row.at_css("form[action='/admin/organizations/#{organization.id}/support'][method=post]")
        expect(form).to be_present
        expect(form.at_css("button")["aria-label"]).to eq("Abrir el panel de Club Atlético Norte")
        expect(form.ancestors("a")).to be_empty
        expect(row.at_css("a[href='/admin/organizations/#{organization.id}']")).to be_present
      end

      it "has an entry in the navigation rail" do
        get "/admin/organizations"

        expect(response.body).to include('aria-current="page"', "Organizaciones")
      end
    end

    describe "GET /admin/organizations/:id" do
      it "shows members with role and link to the user, and pending invitations only" do
        create(:invitation, organization: organization, email: "pending@test.com", role: "coach")
        create(:invitation, :revoked, organization: organization, email: "revoked@test.com")

        get "/admin/organizations/#{organization.id}"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Laura", "Pablo", "Propietario", "Asistente")
        expect(response.body).to include("/admin/users/#{owner.user_id}")
        expect(response.body).to include("pending@test.com")
        expect(response.body).not_to include("revoked@test.com")
      end

      it "never shows invitation tokens to staff" do
        invitation = create(:invitation, organization: organization)

        get "/admin/organizations/#{organization.id}"

        expect(response.body).not_to include(invitation.token)
      end

      it "offers to open the organization's panel in support mode (NUTRI-075)" do
        get "/admin/organizations/#{organization.id}"

        form = Nokogiri::HTML(response.body).at_css("form[action='/admin/organizations/#{organization.id}/support']")
        expect(form["method"]).to eq("post")
        expect(form.at_css("button.btn-support").text).to include("Abrir panel")
      end

      it "lists the staff's latest support activity, newest first (NUTRI-075)" do
        staff = create(:admin, email: "sara@nutriforma.test")
        block = create(:block, organization: organization)
        create(:support_event, admin: staff, organization: organization, action: "enter", created_at: 3.minutes.ago)
        create(:support_event, admin: staff, organization: organization, action: "create", created_at: 2.minutes.ago,
                               resource_type: "Block", resource_id: block.id, detail: "blocks#create")
        create(:support_event, admin: staff, organization: organization, action: "exit", created_at: 1.minute.ago)
        create(:support_event, admin: staff, organization: create(:organization), action: "destroy")

        get "/admin/organizations/#{organization.id}"

        rows = Nokogiri::HTML(response.body).css("ol li.support-event")
        expect(rows.size).to eq(3)
        expect(rows.map { |row| row.at_css(".support-action").text }).to eq(%w[Sale Crea Entra])
        expect(rows.map { |row| row.text }).to all(include("sara@nutriforma.test"))
        expect(rows[1].at_css(".support-action-create")).to be_present
        expect(rows[1].text.squish).to include("Bloque ##{block.id.first(8)}")
        expect(rows[1].at_css("time")["datetime"]).to be_present
      end

      it "keeps the support activity to the latest 20 events" do
        staff = create(:admin)
        21.times { |i| create(:support_event, admin: staff, organization: organization, action: "update", created_at: i.minutes.ago) }

        get "/admin/organizations/#{organization.id}"

        expect(Nokogiri::HTML(response.body).css("li.support-event").size).to eq(20)
      end

      it "says when no staff member has opened the panel yet" do
        get "/admin/organizations/#{organization.id}"

        expect(response.body).to include(I18n.t("backoffice.organizations.support.activity_empty"))
        expect(Nokogiri::HTML(response.body).css("li.support-event")).to be_empty
      end

      it "returns 404 for an unknown organization" do
        get "/admin/organizations/#{SecureRandom.uuid}"

        expect(response).to have_http_status(:not_found)
      end
    end

    describe "GET /admin/users/:id" do
      it "shows the account role and the organizations linking to each" do
        get "/admin/users/#{owner.user_id}"

        expect(response.body).to include("Entrenador", "Club Atlético Norte", "/admin/organizations/#{organization.id}")
      end

      it "shows an empty state for an athlete" do
        get "/admin/users/#{create(:user).id}"

        expect(response.body).to include("Atleta", "No pertenece a ninguna organización.")
      end
    end
  end
end
