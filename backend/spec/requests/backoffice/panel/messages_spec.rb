# frozen_string_literal: true

require "rails_helper"

# NUTRI-060: the coach side's messages in the web panel (inbox, thread,
# composer, «Comentar» anchors) and its permission matrix.
RSpec.describe "Coach panel messages", type: :request do
  let(:organization) { create(:organization, name: "Estudio Vidal") }
  let!(:owner) { create(:membership, :owner, organization: organization, created_at: 2.days.ago).user }
  let!(:coach) { create(:membership, organization: organization, role: "coach", created_at: 1.day.ago).user }
  let!(:other_coach) { create(:membership, organization: organization, role: "coach").user }
  let!(:assistant) { create(:membership, organization: organization, role: "assistant").user }
  let(:client) { create(:user, name: "Marta Ruiz") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:conversation) { Conversation.for_link(link) }
  let(:path) { "/admin/panel/clients/#{link.id}/conversation" }
  let(:plan_start) { Time.zone.today.beginning_of_week }
  let(:training_plan) { create(:training_plan, user: client, starts_on: plan_start) }
  let(:session) { create(:session, training_plan: training_plan, day: 2, name: "Fuerza A") }

  before { create(:coach_client_assistant, coach_client: link, assistant: assistant) }

  def page
    Nokogiri::HTML(response.body)
  end

  describe "permission matrix" do
    # [reads, writes]: out of reach is 404, no permission is 403
    {
      owner: [ :ok, :see_other ], coach: [ :ok, :see_other ], assistant: [ :ok, :forbidden ],
      other_coach: [ :not_found, :not_found ]
    }.each do |role, (reads, writes)|
      it "#{role}: read #{reads}, write #{writes}" do
        user = send(role)
        say(conversation, client, "hola")
        sign_in_coach(user)

        get path
        expect(response).to have_http_status(reads)

        post path, params: { body: "respuesta" }
        expect(response).to have_http_status(writes)
        expect(conversation.messages.where(sender: user).count).to eq(writes == :see_other ? 1 : 0)
      end
    end

    it "answers 404 for a client of another organization" do
      foreign = create(:coach_client, :active)
      sign_in_coach(owner)

      get "/admin/panel/clients/#{foreign.id}/conversation"
      expect(response).to have_http_status(:not_found)
      post "/admin/panel/clients/#{foreign.id}/conversation", params: { body: "x" }
      expect(response).to have_http_status(:not_found)
    end

    it "answers 404 for an invitation without client yet" do
      invited = create(:coach_client, organization: organization, coach: owner)
      sign_in_coach(owner)

      get "/admin/panel/clients/#{invited.id}/conversation"
      expect(response).to have_http_status(:not_found)
    end

    it "redirects a visitor to the login" do
      get path

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "inbox" do
    it "lists conversations with their unread count and shows the nav badge" do
      say(conversation, client, "Me duele la rodilla")
      quiet = create(:coach_client, :active, organization: organization, coach: coach, client: create(:user, name: "Pablo Sanz"))
      say(Conversation.for_link(quiet), quiet.coach, "Buen trabajo")
      sign_in_coach(coach)

      get "/admin/panel/messages"

      expect(response).to have_http_status(:ok)
      row = page.at("#conversation_#{conversation.id}")
      expect(row.text).to include("Marta Ruiz", "Me duele la rodilla")
      expect(row.at("a")["href"]).to eq(path)
      expect(row.at("a")["aria-label"]).to eq("Marta Ruiz: 1 mensaje sin leer")
      expect(page.at("#conversation_#{Conversation.for_link(quiet).id}").text).to include("Equipo: Buen trabajo")
      expect(page.css('nav a[href="/admin/panel/messages"][aria-label="Mensajes (1 sin leer)"]')).not_to be_empty
    end

    it "shows the empty state" do
      sign_in_coach(coach)

      get "/admin/panel/messages"

      expect(response.body).to include("Todavía no hay conversaciones")
    end

    it "only lists the clients in reach" do
      say(conversation, client, "hola")
      [ [ other_coach, false ], [ coach, true ], [ owner, true ], [ assistant, true ] ].each do |user, sees|
        delete "/admin/sign_out" if user != other_coach
        sign_in_coach(user)
        get "/admin/panel/messages"
        expect(response.body.include?("Marta Ruiz")).to eq(sees), user.email
      end
    end

    it "is read only for an unassigned assistant: empty" do
      lone = create(:membership, organization: organization, role: "assistant").user
      say(conversation, client, "hola")
      sign_in_coach(lone)

      get "/admin/panel/messages"

      expect(response.body).not_to include("Marta Ruiz")
    end
  end

  describe "thread" do
    before { sign_in_coach(coach) }

    it "shows the messages, the composer and the polling interval, and reads the thread" do
      say(conversation, client, "Hola entrenador")
      say(conversation, coach, "Hola Marta")

      get path

      expect(response).to have_http_status(:ok)
      expect(page.at("#message-thread").text).to include("Hola entrenador", "Hola Marta", "Cliente")
      expect(page.at("#message-form textarea[name=body][required]")).to be_present
      poll = page.at("[data-controller=message-poll]")
      expect(poll["data-message-poll-interval-value"]).to eq((Conversation::POLL_INTERVAL_SECONDS * 1000).to_s)
      expect(poll["data-message-poll-url-value"]).to eq("#{path}?fragment=1")
      expect(conversation.reload.unread_count(:coach)).to eq(0)
    end

    it "serves the thread alone as a fragment for polling" do
      say(conversation, client, "Nuevo mensaje")

      get path, params: { fragment: 1 }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Nuevo mensaje")
      expect(response.body).not_to include("<html", "message-form")
    end

    it "shows the empty thread" do
      get path

      expect(response.body).to include("Aún no hay mensajes")
    end

    it "does not mark as read for an assistant, who has no composer" do
      say(conversation, client, "hola")
      sign_in_coach(assistant)

      get path

      expect(page.at("#message-form")).to be_nil
      expect(page.at("#message-readonly").text).to include("no escribir")
      expect(conversation.reload.unread_count(:coach)).to eq(1)
    end

    it "is read only for an archived client" do
      say(conversation, client, "adiós")
      link.update!(status: "archived", archived_at: Time.current)

      get path

      expect(response).to have_http_status(:ok)
      expect(page.at("#message-form")).to be_nil
      expect(response.body).to include("adiós", "archivado")
      post path, params: { body: "aún?" }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "sending" do
    before { sign_in_coach(coach) }

    it "creates the message and goes back to the thread" do
      post path, params: { body: "  Ánimo con la semana  " }

      expect(response).to redirect_to(path)
      expect(conversation.messages.last).to have_attributes(body: "Ánimo con la semana", sender: coach)
      follow_redirect!
      expect(response.body).to include("Ánimo con la semana")
    end

    it "notifies the client" do
      expect { post path, params: { body: "Hola" } }.to change { client.notices.where(kind: "message_new").count }.by(1)
    end

    it "keeps the draft and says why when the message is blank" do
      post path, params: { body: "   ", session_id: session.id }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#message-error").text).to include("no puede estar vacío")
      expect(page.at("#message-anchor input[name=session_id]")["value"]).to eq(session.id)
      expect(Message.count).to eq(0)
    end

    it "rejects a non-https image" do
      post path, params: { body: "mira", image_url: "http://x.test/a.png" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#message-error").text).to include("URL https")
    end

    it "ignores a malformed body parameter" do
      post path, params: { body: { a: "b" } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "anchors" do
    before { sign_in_coach(coach) }

    it "pre-fills the composer with the session of the client" do
      get path, params: { session_id: session.id }

      expect(page.at("#message-anchor").text).to include("Comentando: Sesión", "Fuerza A")
      expect(page.at("#message-anchor input[name=session_id]")["value"]).to eq(session.id)
    end

    it "ignores a session of another client" do
      foreign = create(:session, training_plan: create(:training_plan))

      get path, params: { session_id: foreign.id }

      expect(page.at("#message-anchor")).to be_nil
    end

    it "sends the comment anchored and links the message back to that day" do
      post path, params: { body: "Revisa la técnica", session_id: session.id }

      expect(conversation.messages.last.session).to eq(session)
      follow_redirect!
      anchor = page.at("#message_#{conversation.messages.last.id} a.message-anchor")
      day = plan_start + 1
      expect(anchor["href"]).to eq("/admin/panel/clients/#{link.id}/calendar?date=#{day.iso8601}#session_#{session.id}")
      expect(anchor.text).to include("Fuerza A")
    end

    it "anchors a meal" do
      meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: plan_start), day: 3)

      post path, params: { body: "Más proteína", meal_id: meal.id }

      expect(conversation.messages.last.meal).to eq(meal)
    end

    it "shows the anchor without a link to who can't read the calendar" do
      say(conversation, client, "sobre la sesión", session_id: session.id)
      allow_any_instance_of(ClientCalendarPolicy).to receive(:show?).and_return(false)

      get path

      expect(page.at("#message-thread a.message-anchor")).to be_nil
      expect(page.at("#message-thread span.message-anchor").text).to include("Fuerza A")
    end
  end

  describe "«Comentar» in the calendar" do
    let!(:planned) { session }

    def comment_links
      page.css("a[data-calendar-item-comment]").map { |a| a["href"] }
    end

    it "is offered to who may write, with the anchor in the link" do
      sign_in_coach(coach)

      get "/admin/panel/clients/#{link.id}/calendar", params: { date: (plan_start + 1).iso8601 }

      expect(comment_links).to include("#{path}?session_id=#{planned.id}")
    end

    it "is offered on a completed session too" do
      create(:completion, user: client, kind: "session", entity_id: planned.id, plan_id: training_plan.id)
      sign_in_coach(coach)

      get "/admin/panel/clients/#{link.id}/calendar", params: { date: (plan_start + 1).iso8601 }

      expect(comment_links).to include("#{path}?session_id=#{planned.id}")
    end

    it "is hidden from an assistant" do
      sign_in_coach(assistant)

      get "/admin/panel/clients/#{link.id}/calendar", params: { date: (plan_start + 1).iso8601 }

      expect(response).to have_http_status(:ok)
      expect(comment_links).to be_empty
    end
  end

  describe "client file" do
    it "links to the conversation with the unread count" do
      say(conversation, client, "hola")
      sign_in_coach(coach)

      get "/admin/panel/clients/#{link.id}"

      expect(page.at("#client-messages-link")["href"]).to eq(path)
      expect(page.at("#client-messages-link")["aria-label"]).to eq("Mensajes (1 sin leer)")
    end

    it "shows the link to an assistant too (read only)" do
      sign_in_coach(assistant)

      get "/admin/panel/clients/#{link.id}"

      expect(page.at("#client-messages-link")).to be_present
    end
  end

  describe "staff support mode" do
    let(:admin) { create(:admin) }

    before do
      say(conversation, client, "hola")
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "reads the inbox and the thread without marking anything read" do
      get "/admin/panel/messages"
      expect(response.body).to include("Marta Ruiz")

      get path
      expect(response).to have_http_status(:ok)
      expect(page.at("#message-form")).to be_nil
      expect(page.at("#message-readonly").text).to include("modo soporte")
      expect(conversation.reload.unread_count(:coach)).to eq(1)
    end

    it "cannot send" do
      expect { post path, params: { body: "x" } }.not_to change(Message, :count)
      expect(response).to have_http_status(:forbidden)
    end
  end

  it "keeps the English locale complete" do
    I18n.with_locale(:en) do
      expect(I18n.t("backoffice.panel.messages.send")).to eq("Send")
      expect(I18n.t("backoffice.panel.nav.messages_unread", count: 2)).to eq("Messages (2 unread)")
    end
  end
end
