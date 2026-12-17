# frozen_string_literal: true

require "rails_helper"

# «Equipo» of the client's file in the coach panel (NUTRI-101): the coach
# responsible and the assigned assistants, over ManageCoachClient and
# CoachClientPolicy (reassign? owner only, manage_assistants? owner all /
# coach own). Scope first (out of reach or another organization → 404), then
# authorize (→ 403).
RSpec.describe "Coach panel client team", type: :request do
  let(:organization) { create(:organization, name: "Estudio Vidal Trail") }
  let!(:owner) do
    create(:membership, :owner, organization: organization, created_at: 2.days.ago,
                                user: create(:user, :coach, name: "Marta Vidal")).user
  end
  let!(:coach) do
    create(:membership, organization: organization, created_at: 1.day.ago,
                        user: create(:user, :coach, name: "Carlos Vera")).user
  end
  let!(:diego) do
    create(:membership, :assistant, organization: organization,
                                    user: create(:user, :coach, name: "Diego Santos", email: "diego@estudio.test")).user
  end
  let(:other_coach) { create(:membership, organization: organization, user: create(:user, :coach, name: "Diana Paz")).user }
  let(:ana) do
    create(:coach_client, :active, organization: organization, coach: coach, client: create(:user, name: "Ana Martín"))
  end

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

  def page
    Nokogiri::HTML(response.body)
  end

  def team
    page.at_css("section#client-team")
  end

  def coach_select
    page.at_css("form[action='/admin/panel/clients/#{ana.id}/coach'] select[name='client[coach_id]']")
  end

  def assistant_select
    page.at_css("form[action='/admin/panel/clients/#{ana.id}/assistants'] select[name=user_id]")
  end

  def remove_forms
    page.css("form[action^='/admin/panel/clients/#{ana.id}/assistants/']")
  end

  def team_t(key, **)
    I18n.t("backoffice.panel.clients.team.#{key}", **)
  end

  describe "the «Equipo» block" do
    it "shows the owner the coach select (current coach selected) and the assistants to add" do
      sign_in_coach(owner)
      get "/admin/panel/clients/#{ana.id}"

      expect(response).to have_http_status(:ok)
      expect(team.text).to include(team_t("title"), "Carlos Vera", team_t("assistants_none"))
      expect(coach_select.css("option").pluck("value")).to eq([ owner.id, coach.id ])
      expect(coach_select.at_css("option[selected]")["value"]).to eq(coach.id)
      expect(page.at_css("form[action='/admin/panel/clients/#{ana.id}/coach']")["data-turbo-confirm"])
        .to eq(team_t("coach_confirm", name: "Ana Martín"))
      expect(page.at_css("label[for='team-coach-select']")).to be_present
      expect(assistant_select.css("option").map(&:text)).to eq([ "Diego Santos" ])
    end

    it "lists the assigned assistants with «Quitar» and leaves them out of the add select" do
      create(:coach_client_assistant, coach_client: ana, assistant: diego)
      other = create(:membership, :assistant, organization: organization, user: create(:user, name: "Eva Gil")).user
      sign_in_coach(owner)
      get "/admin/panel/clients/#{ana.id}"

      expect(team.at_css("#team-assistants").text).to include("Diego Santos", "diego@estudio.test")
      expect(remove_forms.map { |form| form["action"] }).to eq([ "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}" ])
      expect(remove_forms.first.at_css("button")["aria-label"]).to eq(team_t("remove_named", name: "Diego Santos"))
      expect(assistant_select.css("option").pluck("value")).to eq([ other.id ])
    end

    it "shows no coach select to an owner who is the only coach (nobody else to pick)" do
      solo = create(:membership, :owner, user: create(:user, :coach, name: "Sol Única")).user
      link = create(:coach_client, :active, organization: solo.organizations.first, coach: solo)
      sign_in_coach(solo)
      get "/admin/panel/clients/#{link.id}"

      expect(team.text).to include("Sol Única")
      expect(page.at_css("form[action='/admin/panel/clients/#{link.id}/coach']")).to be_nil
    end

    it "says so when every assistant is already assigned" do
      create(:coach_client_assistant, coach_client: ana, assistant: diego)
      sign_in_coach(owner)
      get "/admin/panel/clients/#{ana.id}"

      expect(assistant_select).to be_nil
      expect(team.text).to include(team_t("all_assigned"))
    end

    it "shows a coach on their own client no coach select, but the assistants' controls" do
      sign_in_coach(coach)
      get "/admin/panel/clients/#{ana.id}"

      expect(team.text).to include("Carlos Vera")
      expect(coach_select).to be_nil
      expect(page.at_css("form[action='/admin/panel/clients/#{ana.id}/coach']")).to be_nil
      expect(assistant_select).to be_present
    end

    it "shows an assigned assistant the team read-only" do
      create(:coach_client_assistant, coach_client: ana, assistant: diego)
      sign_in_coach(diego)
      get "/admin/panel/clients/#{ana.id}"

      expect(team.text).to include("Carlos Vera", "Diego Santos")
      expect(team.css("form")).to be_empty
    end

    context "when the organization has no assistants" do
      let!(:diego) { nil }

      it "tells the owner, with a link to Ajustes to invite them" do
        sign_in_coach(owner)
        get "/admin/panel/clients/#{ana.id}"

        expect(team.at_css("#team-no-assistants").text).to include(team_t("no_org_assistants"))
        expect(team.at_css("#team-no-assistants a[href='/admin/panel/settings']")).to be_present
      end

      it "tells a coach without the link (they don't manage members)" do
        sign_in_coach(coach)
        get "/admin/panel/clients/#{ana.id}"

        expect(team.at_css("#team-no-assistants").text).to include(team_t("no_org_assistants"))
        expect(team.at_css("#team-no-assistants a")).to be_nil
      end
    end

    it "is not shown for an invited or archived client" do
      invited = create(:coach_client, organization: organization, coach: coach, email: "nuevo@estudio.test")
      archived = create(:coach_client, :active, :archived, organization: organization, coach: coach,
                                                           client: create(:user, name: "Carla Antigua"))
      sign_in_coach(owner)

      [ invited, archived ].each do |link|
        get "/admin/panel/clients/#{link.id}"
        expect(response).to have_http_status(:ok)
        expect(team).to be_nil
      end
    end
  end

  describe "PATCH /admin/panel/clients/:client_id/coach" do
    it "lets the owner change the coach: 303 to the file, which shows the new one" do
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: other_coach.id } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/clients/#{ana.id}")
      expect(ana.reload.coach).to eq(other_coach)
      follow_redirect!
      expect(response.body).to include(team_t("coach_changed", name: "Diana Paz"))
      expect(team.at_css("#team-coach").text).to include("Diana Paz")
    end

    it "is 403 for a coach who isn't the owner, even on their own client, and changes nothing" do
      sign_in_coach(coach)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: other_coach.id } }

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))
      expect(ana.reload.coach).to eq(coach)
    end

    it "is 403 for an assigned assistant and 404 for one not assigned" do
      sign_in_coach(diego)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: diego.id } }
      expect(response).to have_http_status(:not_found)

      create(:coach_client_assistant, coach_client: ana, assistant: diego)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: diego.id } }
      expect(response).to have_http_status(:forbidden)
      expect(ana.reload.coach).to eq(coach)
    end

    it "shows the rule inline with 422 when the new coach isn't an owner/coach member" do
      outsider = create(:user, :coach)
      sign_in_coach(owner)

      [ diego.id, outsider.id, "not-a-uuid", "" ].each do |coach_id|
        patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: coach_id } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("[role=alert]").text)
          .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.invalid_coach"))
        expect(team).to be_present
        expect(ana.reload.coach).to eq(coach)
      end
    end

    it "shows the archived rule with 422 on an archived client" do
      archived = create(:coach_client, :active, :archived, organization: organization, coach: coach)
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{archived.id}/coach", params: { client: { coach_id: other_coach.id } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("[role=alert]").text)
        .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.archived"))
      expect(archived.reload.coach).to eq(coach)
    end

    it "is 400 for a malformed form" do
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: "x" }

      expect(response).to have_http_status(:bad_request)
    end

    it "is 400 when the form is missing, changing nothing" do
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{ana.id}/coach"

      expect(response).to have_http_status(:bad_request)
      expect(ana.reload.coach).to eq(coach)
    end

    it "is 404 for a coach on another coach's client" do
      bruno = create(:coach_client, :active, organization: organization, coach: other_coach)
      sign_in_coach(coach)
      patch "/admin/panel/clients/#{bruno.id}/coach", params: { client: { coach_id: coach.id } }

      expect(response).to have_http_status(:not_found)
      expect(bruno.reload.coach).to eq(other_coach)
    end

    it "moves the client out of the previous coach's reach and into the new one's" do
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: other_coach.id } }
      expect(response).to have_http_status(:see_other)

      sign_in_coach(coach)
      get "/admin/panel/clients/#{ana.id}"
      expect(response).to have_http_status(:not_found)

      sign_in_coach(other_coach)
      get "/admin/panel/clients/#{ana.id}"
      expect(response).to have_http_status(:ok)
      expect(team.at_css("#team-coach").text).to include("Diana Paz")
    end

    it "is 404 for another organization's client and leaks nothing of it" do
      foreign = create(:coach_client, :active, client: create(:user, name: "Zoe Foránea"))
      sign_in_coach(owner)
      patch "/admin/panel/clients/#{foreign.id}/coach", params: { client: { coach_id: coach.id } }

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Zoe Foránea")
      expect(foreign.reload.coach).not_to eq(coach)
    end
  end

  describe "POST /admin/panel/clients/:client_id/assistants" do
    it "lets the owner assign Diego, who then sees the client on Inicio and Clientes, read-only" do
      sign_in_coach(owner)
      expect { post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: diego.id } }
        .to change(ana.coach_client_assistants, :count).by(1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/clients/#{ana.id}")
      follow_redirect!
      expect(response.body).to include(team_t("assistant_added", name: "Diego Santos"))
      expect(team.at_css("#team-assistants").text).to include("Diego Santos")

      create(:checkin, user: ana.client, date: Time.zone.today, week: 1)
      sign_in_coach(diego)
      get "/admin/panel"
      expect(page.at_css("a[href='/admin/panel/clients?#{{ status: [ 'active' ] }.to_query}']").text).to include("1")
      expect(page.css("section a[href='/admin/panel/clients/#{ana.id}']")).to be_present
      expect(page.at_css("#dashboard-empty")).to be_nil

      get "/admin/panel/clients"
      expect(page.css("turbo-frame#clients_list a[href='/admin/panel/clients/#{ana.id}']")).to be_present

      get "/admin/panel/clients/#{ana.id}"
      expect(response).to have_http_status(:ok)
      expect(team.css("form")).to be_empty
      expect(page.css("form[action*='#{ana.id}']")).to be_empty
    end

    it "lets a coach assign an assistant to their own client and is idempotent" do
      sign_in_coach(coach)
      2.times { post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: diego.id } }

      expect(response).to have_http_status(:see_other)
      expect(ana.assistants).to eq([ diego ])
    end

    it "is 404 for a coach on another coach's client" do
      bruno = create(:coach_client, :active, organization: organization, coach: other_coach)
      sign_in_coach(coach)
      post "/admin/panel/clients/#{bruno.id}/assistants", params: { user_id: diego.id }

      expect(response).to have_http_status(:not_found)
      expect(bruno.assistants).to be_empty
    end

    it "doesn't let an assistant assign themselves: 404 when not assigned, 403 when assigned" do
      bruno = create(:coach_client, :active, organization: organization, coach: other_coach)
      create(:coach_client_assistant, coach_client: ana, assistant: diego)
      helper = create(:membership, :assistant, organization: organization).user
      sign_in_coach(diego)

      post "/admin/panel/clients/#{bruno.id}/assistants", params: { user_id: diego.id }
      expect(response).to have_http_status(:not_found)
      expect(bruno.assistants).to be_empty

      post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: helper.id }
      expect(response).to have_http_status(:forbidden)
      expect(ana.assistants).to eq([ diego ])
    end

    it "shows the rule inline with 422 when the user isn't an assistant of the organization" do
      outsider = create(:membership, :assistant).user
      sign_in_coach(owner)

      [ coach.id, outsider.id, "not-a-uuid" ].each do |user_id|
        post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: user_id }

        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("[role=alert]").text)
          .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.invalid_assistant"))
      end
      expect(ana.assistants).to be_empty
    end

    it "is 422, not a 500, for a missing or malformed user_id" do
      sign_in_coach(owner)

      [ {}, { user_id: [ diego.id ] }, { user_id: { id: diego.id } } ].each do |params|
        post "/admin/panel/clients/#{ana.id}/assistants", params: params

        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("[role=alert]").text)
          .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.invalid_assistant"))
      end
      expect(ana.assistants).to be_empty
    end

    it "shows the archived rule with 422 on an archived client, assigning nobody" do
      archived = create(:coach_client, :active, :archived, organization: organization, coach: coach)
      sign_in_coach(owner)
      post "/admin/panel/clients/#{archived.id}/assistants", params: { user_id: diego.id }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("[role=alert]").text)
        .to include(I18n.t("activerecord.errors.models.coach_client.attributes.base.archived"))
      expect(archived.assistants).to be_empty
    end

    it "is 404 for another organization's client" do
      foreign = create(:coach_client, :active)
      sign_in_coach(owner)
      post "/admin/panel/clients/#{foreign.id}/assistants", params: { user_id: diego.id }

      expect(response).to have_http_status(:not_found)
      expect(foreign.assistants).to be_empty
    end
  end

  describe "DELETE /admin/panel/clients/:client_id/assistants/:id" do
    before { create(:coach_client_assistant, coach_client: ana, assistant: diego) }

    it "lets the owner remove an assistant, who then loses the client (404)" do
      sign_in_coach(owner)
      delete "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}"

      expect(response).to have_http_status(:see_other)
      expect(ana.assistants).to be_empty
      follow_redirect!
      expect(response.body).to include(team_t("assistant_removed", name: "Diego Santos"))
      expect(team.text).to include(team_t("assistants_none"))

      sign_in_coach(diego)
      get "/admin/panel/clients/#{ana.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "lets a coach remove one from their own client, idempotently" do
      sign_in_coach(coach)
      2.times { delete "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}" }

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include(team_t("assistant_removed_generic"))
      expect(ana.assistants).to be_empty
    end

    it "is 403 for the assigned assistant and keeps the assignment" do
      sign_in_coach(diego)
      delete "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}"

      expect(response).to have_http_status(:forbidden)
      expect(ana.assistants).to eq([ diego ])
    end

    it "is 404 for a coach on another coach's client and for an assistant on a client not assigned to them" do
      bruno = create(:coach_client, :active, organization: organization, coach: other_coach)
      helper = create(:membership, :assistant, organization: organization).user
      create(:coach_client_assistant, coach_client: bruno, assistant: helper)

      sign_in_coach(coach)
      delete "/admin/panel/clients/#{bruno.id}/assistants/#{helper.id}"
      expect(response).to have_http_status(:not_found)

      sign_in_coach(diego)
      delete "/admin/panel/clients/#{bruno.id}/assistants/#{helper.id}"
      expect(response).to have_http_status(:not_found)
      expect(bruno.assistants).to eq([ helper ])
    end

    it "is 404 for another organization's client" do
      foreign = create(:coach_client, :active)
      foreign_assistant = create(:membership, :assistant, organization: foreign.organization).user
      create(:coach_client_assistant, coach_client: foreign, assistant: foreign_assistant)
      sign_in_coach(owner)
      delete "/admin/panel/clients/#{foreign.id}/assistants/#{foreign_assistant.id}"

      expect(response).to have_http_status(:not_found)
      expect(foreign.assistants).to eq([ foreign_assistant ])
    end
  end

  describe "in staff support mode" do
    let(:admin) { create(:admin, name: "Sara Staff") }

    before do
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "shows the coach select and reassigns as the owner, audited" do
      get "/admin/panel/clients/#{ana.id}"
      expect(coach_select).to be_present

      expect { patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: owner.id } } }
        .to change(SupportEvent, :count).by(1)
      expect(ana.reload.coach).to eq(owner)
      expect(SupportEvent.recent.first).to have_attributes(action: "update", resource_type: "CoachClient",
                                                           resource_id: ana.id, detail: "client_coaches#update")
    end

    it "adds and removes assistants, each an audited update of the link" do
      post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: diego.id }
      expect(ana.assistants).to eq([ diego ])
      expect(SupportEvent.recent.first).to have_attributes(action: "update", resource_type: "CoachClient",
                                                           resource_id: ana.id, detail: "client_assistants#create")

      delete "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}"
      expect(ana.reload.assistants).to be_empty
      expect(SupportEvent.recent.first).to have_attributes(action: "update", detail: "client_assistants#destroy")
    end

    it "leaves no event when the change is refused (422)" do
      expect { post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: coach.id } }
        .not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "leaves no event when the coach change is refused (422)" do
      expect { patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: diego.id } } }
        .not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(ana.reload.coach).to eq(coach)
    end

    it "is 404 for another organization's client on every team route, changing and recording nothing" do
      foreign = create(:coach_client, :active)
      foreign_coach = foreign.coach
      foreign_assistant = create(:membership, :assistant, organization: foreign.organization).user
      create(:coach_client_assistant, coach_client: foreign, assistant: foreign_assistant)

      expect do
        patch "/admin/panel/clients/#{foreign.id}/coach", params: { client: { coach_id: owner.id } }
        expect(response).to have_http_status(:not_found)
        post "/admin/panel/clients/#{foreign.id}/assistants", params: { user_id: diego.id }
        expect(response).to have_http_status(:not_found)
        delete "/admin/panel/clients/#{foreign.id}/assistants/#{foreign_assistant.id}"
        expect(response).to have_http_status(:not_found)
      end.not_to change(SupportEvent, :count)
      expect(foreign.reload.coach).to eq(foreign_coach)
      expect(foreign.assistants).to eq([ foreign_assistant ])
    end
  end

  describe "without a session" do
    it "sends every team route to the sign-in page, changing nothing" do
      create(:coach_client_assistant, coach_client: ana, assistant: diego)

      patch "/admin/panel/clients/#{ana.id}/coach", params: { client: { coach_id: owner.id } }
      expect(response).to redirect_to("/admin/sign_in")
      post "/admin/panel/clients/#{ana.id}/assistants", params: { user_id: diego.id }
      expect(response).to redirect_to("/admin/sign_in")
      delete "/admin/panel/clients/#{ana.id}/assistants/#{diego.id}"
      expect(response).to redirect_to("/admin/sign_in")

      expect(ana.reload.coach).to eq(coach)
      expect(ana.assistants).to eq([ diego ])
    end
  end
end
