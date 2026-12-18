# frozen_string_literal: true

require "rails_helper"

# NUTRI-059: the coach's notices and notification preferences in the panel.
RSpec.describe "Coach panel notices", type: :request do
  let(:organization) { create(:organization) }
  let!(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }

  def page
    Nokogiri::HTML(response.body)
  end

  describe "GET /admin/panel/notices" do
    it "requires a coach session" do
      get "/admin/panel/notices"

      expect(response).to redirect_to("/admin/sign_in")
    end

    it "lists the coach's notices with texts, unread marked, and the nav badge" do
      create(:notice, user: coach, kind: "checkin_received",
                      payload: { client_name: "Marta Ruiz", week: 2, coach_client_id: link.id })
      create(:notice, user: coach, kind: "client_inactive", read_at: Time.current,
                      payload: { client_name: "Pablo Sanz", days: 6 })
      create(:notice, kind: "checkin_received", payload: { client_name: "Ajena" })
      sign_in_coach(coach)

      get "/admin/panel/notices"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Marta Ruiz ha enviado su check-in", "Pablo Sanz lleva días sin actividad",
                                       "1 aviso sin leer")
      expect(response.body).not_to include("Ajena")
      expect(page.css(%(a[href="/admin/panel/clients/#{link.id}"]))).not_to be_empty
      expect(page.css('a[aria-label="Avisos (1 sin leer)"]')).not_to be_empty
    end

    it "leaves out the coach's own notices as an athlete" do
      create(:notice, user: coach, kind: "plan_generated")
      sign_in_coach(coach)

      get "/admin/panel/notices"

      expect(response.body).to include(I18n.t("backoffice.panel.notices.empty"))
      expect(response.body).not_to include("Tu plan está listo")
    end

    it "does not link to a client of another organization" do
      foreign = create(:coach_client, :active)
      create(:notice, user: coach, kind: "checkin_received", payload: { client_name: "Marta", coach_client_id: foreign.id })
      sign_in_coach(coach)

      get "/admin/panel/notices"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(foreign.id)
    end

    it "shows the empty state" do
      sign_in_coach(coach)

      get "/admin/panel/notices"

      expect(response.body).to include("Todavía no tienes avisos")
    end

    it "shows the same pages to an assistant of the organization" do
      assistant = create(:membership, organization: organization, role: "assistant").user
      create(:notice, user: assistant, kind: "checkin_received", payload: { client_name: "Marta" })
      sign_in_coach(assistant)

      get "/admin/panel/notices"

      expect(response.body).to include("Marta ha enviado su check-in")
    end
  end

  describe "POST /admin/panel/notices/read_all" do
    it "marks only the coach's notices as read" do
      mine = create(:notice, user: coach, kind: "checkin_received")
      theirs = create(:notice, kind: "checkin_received")
      sign_in_coach(coach)

      post "/admin/panel/notices/read_all"

      expect(response).to redirect_to("/admin/panel/notices")
      expect(mine.reload).to be_read
      expect(theirs.reload).not_to be_read
    end

    it "requires a coach session" do
      post "/admin/panel/notices/read_all"

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "preferences" do
    it "shows the table of coach kinds with the defaults" do
      create(:notification_preference, user: coach, kind: "checkin_received", channel: "email", enabled: false)
      sign_in_coach(coach)

      get "/admin/panel/notification_preferences"

      expect(response).to have_http_status(:ok)
      expect(page.css("tbody tr").size).to eq(NotificationCatalog.coach_kinds.size)
      expect(page.at_css("#pref_checkin_received_email")["checked"]).to be_nil
      expect(page.at_css("#pref_checkin_received_in_app")["checked"]).to be_present
      expect(page.at_css("#pref_daily_digest_push")).to be_nil
    end

    it "saves the toggles" do
      sign_in_coach(coach)

      put "/admin/panel/notification_preferences",
          params: { preferences: { "checkin_received" => { "in_app" => "1", "email" => "0", "push" => "1" },
                                   "bogus" => { "email" => "1" } } }

      expect(response).to redirect_to("/admin/panel/notification_preferences")
      expect(NotificationPreference.enabled?(coach, "checkin_received", "email")).to be(false)
      expect(NotificationPreference.enabled?(coach, "checkin_received", "push")).to be(true)
      expect(coach.notification_preferences.pluck(:kind).uniq).to eq([ "checkin_received" ])
      follow_redirect!
      expect(response.body).to include("Preferencias guardadas.")
    end

    it "requires a coach session" do
      get "/admin/panel/notification_preferences"

      expect(response).to redirect_to("/admin/sign_in")
    end

    it "is linked from the settings page" do
      sign_in_coach(coach)

      get "/admin/panel/settings"

      expect(page.css('a[href="/admin/panel/notification_preferences"]')).not_to be_empty
    end
  end
end
