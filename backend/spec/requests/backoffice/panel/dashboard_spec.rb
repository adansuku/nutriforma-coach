# frozen_string_literal: true

require "rails_helper"

# Coach home in the backoffice (NUTRI-073, task 4): the counts, lists and
# alerts of CoachDashboardQuery (NUTRI-050), within the user's view_clients
# reach. "Today" is 2027-01-13 in the app zone.
RSpec.describe "Coach panel home", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2027, 1, 13) }
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization, user: create(:user, :coach, name: "Olga Ruiz")).user }
  let(:coach) { create(:membership, organization: organization, user: create(:user, :coach, name: "Carlos Vera")).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }

  around { |example| travel_to(Time.utc(2027, 1, 13, 10)) { example.run } }

  def active_link(coach:, name:, accepted_on: today - 30)
    create(:coach_client, :active, organization: organization, coach: coach,
                                   client: create(:user, name: name), accepted_at: accepted_on.in_time_zone.change(hour: 9))
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def section_text(id)
    page.at_css("section[aria-labelledby='#{id}-title']").text.squish
  end

  def count_for(status)
    page.at_css("a[href='/admin/panel/clients?#{{ status: [ status ] }.to_query}']").text.squish
  end

  context "with clients" do
    let!(:ana) { active_link(coach: coach, name: "Ana Martín") }
    let!(:bruno) { active_link(coach: other_coach, name: "Bruno Sanz") }

    before do
      create(:checkin, user: ana.client, date: today - 1, week: 5, adherence: 4, energy: 3)
      create(:checkin, user: bruno.client, date: today, week: 2)
      create(:session, training_plan: create(:training_plan, user: ana.client, starts_on: today - 7), day: 2,
                       name: "Rodaje suave")
      create(:injury, profile: create(:profile, user: bruno.client), area: "rodilla")
      create(:coach_client, organization: organization, coach: coach, email: "late@test.com",
                            expires_at: (today - 1).in_time_zone.change(hour: 12))
      create(:coach_client_assistant, coach_client: ana, assistant: assistant)
    end

    it "greets the owner and shows every client's counts, check-ins, skipped sessions and alerts" do
      sign_in_coach(owner)
      get "/admin/panel"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(I18n.t("backoffice.panel.dashboard.greeting_named", name: "Olga"))
      expect(count_for("active")).to include("2")
      expect(count_for("invited")).to include("1")

      checkins = section_text("dashboard-checkins")
      expect(checkins).to include("Ana Martín", "Bruno Sanz", "Semana 5", "Adherencia 4 de 5", "12 de enero de 2027")
      expect(section_text("dashboard-sessions")).to include("Ana Martín", "Rodaje suave")
      alerts = section_text("dashboard-alerts")
      expect(alerts).to include("Lesión nueva: Rodilla", "Invitación caducada para late@test.com")
      expect(page.css("section a[href='/admin/panel/clients/#{ana.id}']")).to be_present
    end

    it "shows a coach only their own clients" do
      sign_in_coach(coach)
      get "/admin/panel"

      expect(count_for("active")).to include("1")
      expect(response.body).to include("Ana Martín")
      expect(response.body).not_to include("Bruno Sanz")
    end

    it "shows an assistant only the clients assigned to them" do
      sign_in_coach(assistant)
      get "/admin/panel"

      expect(section_text("dashboard-checkins")).to include("Ana Martín")
      expect(response.body).not_to include("Bruno Sanz", "late@test.com")
      # NUTRI-101: no «Invitaciones pendientes» card (always 0 for them).
      expect(count_for("active")).to include("1")
      expect(page.at_css("a[href='/admin/panel/clients?#{{ status: [ 'invited' ] }.to_query}']")).to be_nil
      expect(response.body).not_to include(I18n.t("backoffice.panel.dashboard.counts.invited_clients"))
    end

    it "never shows another organization's clients" do
      foreign = create(:coach_client, :active, client: create(:user, name: "Zoe Foránea"))
      create(:checkin, user: foreign.client, date: today)
      sign_in_coach(owner)
      get "/admin/panel"

      expect(response.body).not_to include("Zoe Foránea")
      expect(page.css("a[href='/admin/panel/clients/#{foreign.id}']")).to be_empty
    end
  end

  context "without clients" do
    it "shows the empty states and the invite call to action for an owner" do
      sign_in_coach(owner)
      get "/admin/panel"

      expect(response.body).to include(I18n.t("backoffice.panel.dashboard.empty.title"),
                                       I18n.t("backoffice.panel.dashboard.checkins.empty"),
                                       I18n.t("backoffice.panel.dashboard.sessions.empty"),
                                       I18n.t("backoffice.panel.dashboard.alerts.empty"))
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_present
    end

    it "offers no invitation to an assistant" do
      sign_in_coach(assistant)
      get "/admin/panel"

      expect(response.body).to include(I18n.t("backoffice.panel.dashboard.empty.body_assigned"))
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_empty
      # NUTRI-101: no button to Clientes (another empty screen) nor invited card.
      expect(page.css("#dashboard-empty a")).to be_empty
      expect(response.body).not_to include(I18n.t("backoffice.panel.dashboard.counts.invited_clients"))
    end
  end
end
