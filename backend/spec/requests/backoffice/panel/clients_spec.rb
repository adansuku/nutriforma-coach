# frozen_string_literal: true

require "rails_helper"

# Coach panel clients (NUTRI-073, task 5): list with filters, invite, the
# client's file and archive/revoke, over the API's domain code. Scope first
# (out of reach or another organization → 404), then authorize (→ 403).
RSpec.describe "Coach panel clients", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization, user: create(:user, :coach, name: "Olga Ruiz")).user }
  let(:coach) { create(:membership, organization: organization, user: create(:user, :coach, name: "Carlos Vera")).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization, user: create(:user, :coach, name: "Diana Paz")).user }

  def page
    Nokogiri::HTML(response.body)
  end

  def active_link(coach:, name:, email: nil)
    client = create(:user, name: name, **(email ? { email: email } : {}))
    create(:coach_client, :active, organization: organization, coach: coach, client: client)
  end

  def list_names
    page.css("turbo-frame#clients_list li").map { |li| li.at_css("a span span").text.squish }
  end

  describe "GET /admin/panel/clients" do
    let!(:ana) { active_link(coach: coach, name: "Ana Martín", email: "ana@club.test") }
    let!(:bruno) { active_link(coach: other_coach, name: "Bruno Sanz") }
    let!(:invited) { create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test") }
    let!(:archived) do
      create(:coach_client, :active, :archived, organization: organization, coach: coach,
                                                client: create(:user, name: "Carla Antigua"))
    end

    before { create(:coach_client_assistant, coach_client: ana, assistant: assistant) }

    it "shows the owner every active and invited client, with the coach column and the invite button" do
      sign_in_coach(owner)
      get "/admin/panel/clients"

      expect(response).to have_http_status(:ok)
      expect(list_names).to contain_exactly("Ana Martín", "Bruno Sanz", "nuevo@club.test")
      expect(response.body).to include("Diana Paz", "Carlos Vera")
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_present
      expect(page.css("input[type=checkbox][name='status[]'][checked]").pluck("value")).to contain_exactly("active", "invited")
    end

    it "shows a coach only their own clients, without the coach column" do
      sign_in_coach(coach)
      get "/admin/panel/clients"

      expect(list_names).to contain_exactly("Ana Martín", "nuevo@club.test")
      expect(response.body).not_to include("Bruno Sanz", I18n.t("backoffice.panel.clients.list.coached_by", name: "Carlos Vera"))
    end

    it "shows an assistant only the assigned clients and no invite button" do
      sign_in_coach(assistant)
      get "/admin/panel/clients"

      expect(list_names).to eq([ "Ana Martín" ])
      expect(page.css("a[href='/admin/panel/clients/new']")).to be_empty
    end

    it "filters by status" do
      sign_in_coach(owner)
      get "/admin/panel/clients", params: { status: %w[archived] }

      expect(list_names).to eq([ "Carla Antigua" ])
      expect(response.body).to include(I18n.t("backoffice.panel.clients.list.count", count: 1))
    end

    it "searches by name, client email and invitation email, case-insensitively" do
      sign_in_coach(owner)

      { "martín" => [ "Ana Martín" ], "ANA@club" => [ "Ana Martín" ], "nuevo@" => [ "nuevo@club.test" ] }
        .each do |query, names|
          get "/admin/panel/clients", params: { q: query }
          expect(list_names).to eq(names), "query #{query.inspect}"
        end
    end

    it "says so when nothing matches" do
      sign_in_coach(owner)
      get "/admin/panel/clients", params: { q: "zzz%" }

      expect(list_names).to be_empty
      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.clients.list.no_results", query: "zzz%")))
    end

    it "answers a Turbo Frame request with the list frame only" do
      sign_in_coach(owner)
      get "/admin/panel/clients", params: { q: "bruno" }, headers: { "Turbo-Frame" => "clients_list" }

      expect(response).to have_http_status(:ok)
      expect(page.css("turbo-frame#clients_list")).to be_present
      expect(list_names).to eq([ "Bruno Sanz" ])
      expect(page.css("nav")).to be_empty
    end

    it "never lists another organization's clients" do
      create(:coach_client, :active, client: create(:user, name: "Zoe Foránea"))
      sign_in_coach(owner)
      get "/admin/panel/clients", params: { status: CoachClient::STATUSES }

      expect(response.body).not_to include("Zoe Foránea")
    end
  end

  it "shows the first-client empty state when there are no clients" do
    sign_in_coach(owner)
    get "/admin/panel/clients"

    expect(response.body).to include(I18n.t("backoffice.panel.clients.empty.title"))
    expect(page.css("input[name=q]")).to be_empty
  end

  it "shows an assistant without clients the assigned empty state, with no button" do
    sign_in_coach(assistant)
    get "/admin/panel/clients"

    list = page.at_css("turbo-frame#clients_list")
    expect(list.text).to include(I18n.t("backoffice.panel.dashboard.empty.body_assigned"))
    expect(list.css("a")).to be_empty
    expect(page.css("a[href='/admin/panel/clients/new']")).to be_empty
  end

  describe "inviting a client" do
    it "shows the form to an owner or coach" do
      sign_in_coach(coach)
      get "/admin/panel/clients/new"

      expect(response).to have_http_status(:ok)
      expect(page.css("form[action='/admin/panel/clients'] input[type=email][name='client[email]']")).to be_present
    end

    it "invites by email: creates the link and redirects to its file, which shows the code and links" do
      sign_in_coach(coach)

      expect { post "/admin/panel/clients", params: { client: { email: " Nueva@Club.test " } } }
        .to change(organization.coach_clients.invited, :count).by(1)

      link = organization.coach_clients.order(:created_at).last
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/clients/#{link.id}")
      expect(link).to have_attributes(email: "nueva@club.test", coach: coach, invited_by: coach)

      follow_redirect!
      expect(response.body).to include(link.code, "nutriforma://join/#{link.code}",
                                       I18n.t("backoffice.panel.clients.invite.created", count: 1),
                                       I18n.t("backoffice.panel.common.invite.for_email", email: "nueva@club.test"))
      # No APP_WEB_URL configured: code and app link only, never a bare path.
      expect(page.css("[data-controller=clipboard]").size).to eq(2)
      expect(response.body).not_to include(I18n.t("backoffice.panel.common.invite.web_link"))
    end

    it "adds the full web join link when the app's web origin is configured" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("APP_WEB_URL", "").and_return("https://app.nutriforma.test/")
      link = create(:coach_client, organization: organization, coach: coach, email: "web@club.test")
      sign_in_coach(coach)
      get "/admin/panel/clients/#{link.id}"

      expect(response.body).to include("https://app.nutriforma.test/join/#{link.code}")
      expect(page.css("[data-controller=clipboard]").size).to eq(3)
    end

    it "invites with a code only when the email is blank" do
      sign_in_coach(owner)

      expect { post "/admin/panel/clients", params: { client: { email: "" } } }
        .to change(CoachClient, :count).by(1)

      link = CoachClient.order(:created_at).last
      expect(link.email).to be_nil
      follow_redirect!
      expect(response.body).to include(link.code, I18n.t("backoffice.panel.common.code_only_invitation"),
                                       I18n.t("backoffice.panel.common.invite.anyone"))
    end

    it "shows an invalid email inline with 422 and creates nothing" do
      sign_in_coach(coach)

      expect { post "/admin/panel/clients", params: { client: { email: "not-an-email" } } }
        .not_to change(CoachClient, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("[role=alert]").text).to include("El email no es válido")
      expect(page.at_css("input[name='client[email]']")["value"]).to eq("not-an-email")
    end

    it "shows a business rule rejection inline (a member's email)" do
      sign_in_coach(owner)
      post "/admin/panel/clients", params: { client: { email: coach.email } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.already_member"))
    end

    # NUTRI-101: the owner may invite on behalf of another coach (as the API).
    describe "on behalf of another coach" do
      def coach_select
        page.at_css("form[action='/admin/panel/clients'] select[name='client[coach_id]']")
      end

      it "offers the owner the organization's coaches, themselves by default, when there is more than one" do
        coach
        sign_in_coach(owner)
        get "/admin/panel/clients/new"

        expect(coach_select.css("option").pluck("value")).to contain_exactly(owner.id, coach.id)
        expect(coach_select.at_css("option[selected]")["value"]).to eq(owner.id)
        expect(response.body).to include(I18n.t("backoffice.panel.clients.invite.coach_hint"))
      end

      it "shows no select to an owner who is the only coach" do
        sign_in_coach(owner)
        get "/admin/panel/clients/new"

        expect(coach_select).to be_nil
      end

      it "shows no select to a coach who isn't the owner" do
        owner
        sign_in_coach(coach)
        get "/admin/panel/clients/new"

        expect(coach_select).to be_nil
      end

      it "lets the owner invite for another coach, as the inviter" do
        sign_in_coach(owner)
        post "/admin/panel/clients", params: { client: { email: "para.carlos@club.test", coach_id: coach.id } }

        link = organization.coach_clients.find_by!(email: "para.carlos@club.test")
        expect(response).to redirect_to("/admin/panel/clients/#{link.id}")
        expect(link).to have_attributes(coach: coach, invited_by: owner, status: "invited")
      end

      it "is 403 for a coach forcing another coach, creating nothing; their own id is fine" do
        owner
        sign_in_coach(coach)

        expect { post "/admin/panel/clients", params: { client: { email: "x@club.test", coach_id: owner.id } } }
          .not_to change(CoachClient, :count)
        expect(response).to have_http_status(:forbidden)

        post "/admin/panel/clients", params: { client: { email: "y@club.test", coach_id: coach.id } }
        expect(organization.coach_clients.find_by!(email: "y@club.test").coach).to eq(coach)
      end

      it "shows an invalid coach inline with 422, keeping the select" do
        coach
        sign_in_coach(owner)
        post "/admin/panel/clients", params: { client: { email: "z@club.test", coach_id: assistant.id } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.invalid_coach"))
        expect(coach_select).to be_present
      end
    end

    it "is 403 for an assistant, on the form and on submit, creating nothing" do
      sign_in_coach(assistant)

      get "/admin/panel/clients/new"
      expect(response).to have_http_status(:forbidden)

      expect { post "/admin/panel/clients", params: { client: { email: "x@club.test" } } }
        .not_to change(CoachClient, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))
    end
  end

  describe "GET /admin/panel/clients/:id" do
    let(:ana) { active_link(coach: coach, name: "Ana Martín") }

    # Render 404s as production does: the test env's detailed error page
    # quotes the spec's own source, which would hide a real leak.
    around do |example|
      config = Rails.application.env_config
      previous = config["action_dispatch.show_detailed_exceptions"]
      config["action_dispatch.show_detailed_exceptions"] = false
      example.run
    ensure
      config["action_dispatch.show_detailed_exceptions"] = previous
    end

    it "shows an active client's file: profile, goals, injuries, diet, weight, check-ins and plans" do
      profile = create(:profile, user: ana.client, sex: "female", age: 29, diet_prefs: %w[vegetarian],
                                 allergies: %w[frutos_secos], food_aversions: "No me gusta el hígado\nNi el brócoli",
                                 secondary_goal: "Correr un 10k\ny ganar fuerza")
      create(:goal, profile: profile, event_type: "half_marathon", target_date: Date.new(2027, 4, 18))
      create(:goal, profile: profile, event_type: "competition", target_date: Date.new(2027, 5, 2))
      create(:injury, profile: profile, area: "tobillo", note: "Esguince leve")
      create(:measurement, user: ana.client, date: 3.weeks.ago.to_date, weight: 64.0)
      create(:measurement, user: ana.client, date: 1.week.ago.to_date, weight: 62.6)
      create(:checkin, user: ana.client, week: 7, date: 1.week.ago.to_date, weight: 62.6, adherence: 5)
      create(:training_plan, user: ana.client, origin: "coach", starts_on: Time.zone.today.beginning_of_week)
      sign_in_coach(coach)

      get "/admin/panel/clients/#{ana.id}"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Ana Martín")
      expect(response.body).to include(
        "del #{I18n.l(Time.zone.today.beginning_of_week, format: :long)}", "29 años", "Mujer", "Perder grasa", "Trail", "Intermedio", "Media maratón, el 18 de abril de 2027",
        "Otra prueba o competición, el 2 de mayo de 2027",
        "Tobillo", "Esguince leve", "Vegetariana", "Frutos secos", "Último peso: 62,6 kg", "Semana 7",
        "Adherencia 5 de 5", I18n.t("backoffice.panel.common.plan_origin.coach"),
        I18n.t("backoffice.panel.clients.show.plans.none")
      )
      expect(page.css("svg.weight-spark polyline")).to be_present
      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.diet.aversions_label"))
      expect(page.css("p.whitespace-pre-line").last.text).to eq("No me gusta el hígado\nNi el brócoli")
      expect(page.at_css("#ficha-secondary-goal").text).to eq("Correr un 10k\ny ganar fuerza")
      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.goal.secondary_label"))
      expect(page.css("form[action='/admin/panel/clients/#{ana.id}/archive'][data-turbo-confirm]")).to be_present
    end

    it "shows an active client without a profile with empty states" do
      sign_in_coach(coach)
      get "/admin/panel/clients/#{ana.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.no_profile"),
                                       I18n.t("backoffice.panel.clients.show.weight.empty"),
                                       I18n.t("backoffice.panel.clients.show.checkins.empty"))
    end

    it "shows a pending invitation with its code, links, expiry and the revoke button" do
      link = create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")
      sign_in_coach(coach)
      get "/admin/panel/clients/#{link.id}"

      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.pending_title"), link.code,
                                       link.invite_url, I18n.t("backoffice.panel.clients.show.revoke"))
      expect(page.at_css("form[action='/admin/panel/clients/#{link.id}/archive']")["data-turbo-confirm"])
        .to eq(I18n.t("backoffice.panel.clients.show.revoke_confirm", count: 1))
    end

    # NUTRI-104: the copy only says «uno de los enlaces» when there are two.
    { "" => 1, "https://app.nutriforma.test" => 2 }.each do |web_url, count|
      it "words the pending invitation for #{count} link(s)" do
        allow(ENV).to receive(:fetch).and_call_original
        allow(ENV).to receive(:fetch).with("APP_WEB_URL", "").and_return(web_url)
        link = create(:coach_client, organization: organization, coach: coach)
        sign_in_coach(coach)

        get "/admin/panel/clients/#{link.id}"

        expect(page.text).to include(I18n.t("backoffice.panel.clients.show.pending_body", count: count))
        expect(page.text.include?("uno de los enlaces")).to eq(count == 2)
        expect(page.at_css("form[action='/admin/panel/clients/#{link.id}/archive']")["data-turbo-confirm"])
          .to eq(I18n.t("backoffice.panel.clients.show.revoke_confirm", count: count))
      end

      it "words the just-created notice for #{count} link(s)" do
        allow(ENV).to receive(:fetch).and_call_original
        allow(ENV).to receive(:fetch).with("APP_WEB_URL", "").and_return(web_url)
        sign_in_coach(coach)

        post "/admin/panel/clients", params: { client: { email: "nueva@club.test" } }
        follow_redirect!

        expect(page.text).to include(I18n.t("backoffice.panel.clients.invite.created", count: count))
      end
    end

    it "calls out an expired invitation" do
      link = create(:coach_client, :expired, organization: organization, coach: coach)
      sign_in_coach(coach)
      get "/admin/panel/clients/#{link.id}"

      expect(response.body).to include(I18n.t("backoffice.panel.common.status.expired"),
                                       I18n.t("backoffice.panel.clients.show.pending_expired"))
    end

    it "shows an archived client as a notice, without data or actions" do
      link = create(:coach_client, :active, :archived, organization: organization, coach: coach)
      create(:checkin, user: link.client, week: 3)
      sign_in_coach(coach)
      get "/admin/panel/clients/#{link.id}"

      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.archived_notice"))
      expect(response.body).not_to include("Semana 3")
      expect(page.css("form[action$='/archive']")).to be_empty
    end

    it "shows an assistant an assigned client's file read-only" do
      create(:coach_client_assistant, coach_client: ana, assistant: assistant)
      sign_in_coach(assistant)
      get "/admin/panel/clients/#{ana.id}"

      expect(response).to have_http_status(:ok)
      expect(page.css("form[action$='/archive']")).to be_empty
    end

    # The owner reaches every client of the organization, not only their own
    # (permission matrix; covered by the removed API overview spec until NUTRI-074).
    it "shows the owner another coach's client file" do
      create(:checkin, user: ana.client, week: 4, date: 1.week.ago.to_date)
      sign_in_coach(owner)
      get "/admin/panel/clients/#{ana.id}"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Ana Martín")
      expect(response.body).to include("Semana 4")
    end

    it "is 404 for another coach's client (coach) and an unassigned client (assistant)" do
      bruno = active_link(coach: other_coach, name: "Bruno Sanz")

      [ coach, assistant ].each do |user|
        sign_in_coach(user)
        get "/admin/panel/clients/#{bruno.id}"
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include("Bruno Sanz")
      end
    end

    it "is 404 for another organization's client and leaks nothing of it" do
      foreign = create(:coach_client, :active, client: create(:user, name: "Zoe Foránea", email: "zoe@fuera.test"))
      sign_in_coach(owner)
      get "/admin/panel/clients/#{foreign.id}"

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Zoe Foránea", "zoe@fuera.test")
    end
  end

  describe "POST /admin/panel/clients/:id/archive" do
    let(:ana) { active_link(coach: coach, name: "Ana Martín") }

    it "archives an active client (coach) and shows the notice" do
      sign_in_coach(coach)
      post "/admin/panel/clients/#{ana.id}/archive"

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/clients/#{ana.id}")
      expect(ana.reload).to have_attributes(status: "archived", archived_at: be_present)
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.archived"))
    end

    it "revokes an invitation (owner, another coach's invitation)" do
      link = create(:coach_client, organization: organization, coach: coach)
      sign_in_coach(owner)
      post "/admin/panel/clients/#{link.id}/archive"

      expect(link.reload).to be_archived
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.clients.show.revoked"))
    end

    it "shows the rule inline with 422 when the link is already archived" do
      link = create(:coach_client, :archived, organization: organization, coach: coach)
      sign_in_coach(coach)
      post "/admin/panel/clients/#{link.id}/archive"

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("[role=alert]").text)
        .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.archived"))
    end

    it "is 403 for an assistant, even on an assigned client, and changes nothing" do
      create(:coach_client_assistant, coach_client: ana, assistant: assistant)
      sign_in_coach(assistant)
      post "/admin/panel/clients/#{ana.id}/archive"

      expect(response).to have_http_status(:forbidden)
      expect(ana.reload).to be_active
    end

    it "is 404 for another coach's client and another organization's" do
      bruno = active_link(coach: other_coach, name: "Bruno Sanz")
      foreign = create(:coach_client, :active)
      sign_in_coach(coach)

      [ bruno, foreign ].each do |link|
        post "/admin/panel/clients/#{link.id}/archive"
        expect(response).to have_http_status(:not_found)
        expect(link.reload).to be_active
      end
    end
  end
end
