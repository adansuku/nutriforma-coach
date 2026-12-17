# frozen_string_literal: true

require "rails_helper"

# NUTRI-053: «Calendario» in the coach nav is a client chooser: the active
# clients in the user's reach, searchable, each opening their calendar.
RSpec.describe "Coach panel calendar chooser", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }

  def page
    Nokogiri::HTML(response.body)
  end

  def active_link(coach:, name:, **attributes)
    create(:coach_client, :active, organization: organization, coach: coach, client: create(:user, name: name),
                                   **attributes)
  end

  def listed_names
    page.css("turbo-frame#calendar_clients li a span.block.font-semibold").map { |node| node.text.squish }
  end

  describe "GET /admin/panel/calendar" do
    let!(:ana) { active_link(coach: coach, name: "Ana Martín") }
    let!(:bruno) { active_link(coach: other_coach, name: "Bruno Sanz", engine_plans: true) }

    before do
      create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")
      create(:coach_client, :active, :archived, organization: organization, coach: coach,
                                                client: create(:user, name: "Carla Antigua"))
      create(:coach_client, :active, organization: create(:organization), client: create(:user, name: "Ajeno Pérez"))
      create(:coach_client_assistant, coach_client: ana, assistant: assistant)
    end

    it "lists the owner's active clients only, each linking to their calendar" do
      sign_in_coach(owner)
      get "/admin/panel/calendar"

      expect(response).to have_http_status(:ok)
      expect(listed_names).to contain_exactly("Ana Martín", "Bruno Sanz")
      expect(page.css("a[href='/admin/panel/clients/#{ana.id}/calendar']")).to be_present
      expect(page.css("a[href='/admin/panel/clients/#{bruno.id}/calendar']").text)
        .to include(I18n.t("backoffice.panel.calendar.chooser.engine_tag"))
      expect(response.body).not_to include("nuevo@club.test", "Carla Antigua", "Ajeno Pérez")
    end

    it "shows a coach only their own clients" do
      sign_in_coach(coach)
      get "/admin/panel/calendar"

      expect(listed_names).to eq([ "Ana Martín" ])
    end

    it "shows an assistant only the assigned clients" do
      sign_in_coach(assistant)
      get "/admin/panel/calendar"

      expect(listed_names).to eq([ "Ana Martín" ])
    end

    it "searches by name inside the Turbo Frame" do
      sign_in_coach(owner)
      get "/admin/panel/calendar", params: { q: "bruno" }, headers: { "Turbo-Frame" => "calendar_clients" }

      expect(response).to have_http_status(:ok)
      expect(listed_names).to eq([ "Bruno Sanz" ])
      expect(response.body).not_to include("<nav")
    end

    it "says so when the search matches nobody" do
      sign_in_coach(owner)
      get "/admin/panel/calendar", params: { q: "zzz" }

      expect(response.body).to include(I18n.t("backoffice.panel.calendar.chooser.no_results", query: "zzz"))
    end

    it "marks «Calendario» as the current nav section, no longer «Próximamente»" do
      sign_in_coach(owner)
      get "/admin/panel/calendar"

      current = page.css("nav a[aria-current='page']").map { |a| a["href"] }.uniq
      expect(current).to eq([ "/admin/panel/calendar" ])
      link = page.at_css("nav a[href='/admin/panel/calendar'][title]")
      expect(link["title"]).to eq(I18n.t("backoffice.panel.nav.calendar"))
    end
  end

  describe "without active clients" do
    it "invites the owner to invite a client" do
      sign_in_coach(owner)
      get "/admin/panel/calendar"

      expect(response.body).to include(I18n.t("backoffice.panel.calendar.chooser.empty.title"))
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_present
      expect(page.css("input[name=q]")).to be_empty
    end

    it "tells an assistant that clients will be assigned, without the invite button" do
      sign_in_coach(assistant)
      get "/admin/panel/calendar"

      expect(response.body).to include(I18n.t("backoffice.panel.calendar.chooser.empty.body_assigned"))
      expect(page.css("main a[href='/admin/panel/clients/new']")).to be_empty
    end
  end
end
