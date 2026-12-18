# frozen_string_literal: true

require "rails_helper"

# NUTRI-054 in the coach panel: the «may swap» checkbox (block editor and
# point edits), the feedback on calendar cards and the session page, and
# «Sesiones recientes» on the client's file.
RSpec.describe "Coach panel session feedback and substitution lock", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:client) { create(:user, name: "Ana Martín") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:base) { "/admin/panel/clients/#{link.id}/calendar" }
  let(:today) { Date.new(2027, 1, 13) }
  let(:plan) { create(:training_plan, user: client, starts_on: today - 2) }
  let(:session) { create(:session, training_plan: plan, day: 3, name: "Fuerza A") }

  around { |example| travel_to(Time.zone.local(2027, 1, 13, 10)) { example.run } }
  before { sign_in_coach(coach) }

  def page
    Nokogiri::HTML(response.body)
  end

  def checkbox(name)
    page.at_css("input[type=checkbox][name='#{name}']")
  end

  def feedback(target = session, **attributes)
    create(:session_feedback, user: client, session_id: target.id, plan_id: target.training_plan_id, **attributes)
  end

  def complete(target)
    create(:completion, user: client, entity_id: target.id, plan_id: target.training_plan_id)
  end

  describe "block editor" do
    it "offers the checkbox on leaf blocks only and persists an unchecked box as false" do
      block = create(:block, organization: organization)

      get "/admin/panel/blocks/#{block.id}/edit"
      expect(checkbox("block[allow_substitutions]")["checked"]).to eq("checked")
      expect(response.body).to include("El cliente puede cambiar ejercicios/recetas")

      patch "/admin/panel/blocks/#{block.id}",
            params: { block: { name: block.name, allow_substitutions: "0", version: block.version } }
      expect(block.reload.allow_substitutions).to be(false)

      get "/admin/panel/blocks/#{block.id}/edit"
      expect(checkbox("block[allow_substitutions]")["checked"]).to be_nil

      get "/admin/panel/blocks/#{create(:block, :week, organization: organization).id}/edit"
      expect(checkbox("block[allow_substitutions]")).to be_nil
    end
  end

  describe "point edits" do
    it "edits a session's lock" do
      get "#{base}/sessions/#{session.id}/edit"
      expect(checkbox("block[allow_substitutions]")["checked"]).to eq("checked")

      patch "#{base}/sessions/#{session.id}", params: { block: { name: "Fuerza A", allow_substitutions: "0" } }

      expect(session.reload.allow_substitutions).to be(false)
    end

    it "edits a meal's lock" do
      meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: today))

      get "#{base}/meals/#{meal.id}/edit"
      expect(checkbox("allow_substitutions")["checked"]).to eq("checked")

      patch "#{base}/meals/#{meal.id}", params: { allow_substitutions: "0", servings: "1" }

      expect(meal.reload.allow_substitutions).to be(false)
    end

    it "shows the client's feedback in full on the session page" do
      complete(session)
      feedback(rpe: 9, comment: "Muy dura la última serie")

      get "#{base}/sessions/#{session.id}/edit"

      expect(page.at_css("#calendar-session-feedback").text).to include("Hecha", "RPE 9", "Muy dura la última serie")
    end
  end

  describe "calendar cards" do
    def card(target)
      page.at_css("##{ActionView::RecordIdentifier.dom_id(target)}")
    end

    it "shows «Omitida», the RPE and the comment marker" do
      done = create(:session, training_plan: plan, day: 2)
      complete(done)
      feedback(done, rpe: 6)
      feedback(skipped: true, comment: "Viaje")

      get base, params: { date: today.iso8601 }

      expect(card(session).text).to include("Omitida", "Con comentario del cliente")
      expect(card(done).text).to include("RPE 6")
      expect(card(done).text).not_to include("Omitida")
      expect(card(done).at_css("a.calendar-feedback-link")["href"]).to include("/sessions/#{done.id}/edit")
    end
  end

  describe "client file «Sesiones recientes»" do
    def section
      get "/admin/panel/clients/#{link.id}"
      page.at_css("section[aria-labelledby='ficha-sessions']")
    end

    it "lists done, skipped and commented sessions of the last 14 days" do
      done = create(:session, training_plan: plan, day: 2, name: "Rodaje")
      complete(done)
      feedback(done, rpe: 7, comment: "Cómodo")
      feedback(skipped: true)
      create(:session, training_plan: plan, day: 1, name: "Pendiente sin nada")
      future = create(:session, training_plan: plan, day: 4, name: "Mañana")
      feedback(future, skipped: true)
      old = create(:session, training_plan: create(:training_plan, user: client, starts_on: today - 14), name: "Antigua")
      complete(old)

      text = section.text

      expect(text).to include("Rodaje", "Hecha", "RPE 7", "Cómodo", "Fuerza A", "Omitida")
      expect(text).not_to include("Pendiente sin nada", "Mañana", "Antigua")
      expect(text.index("Fuerza A")).to be < text.index("Rodaje")
    end

    it "has an empty state" do
      expect(section.text).to include("Sin sesiones hechas, omitidas o comentadas")
    end

    it "shows nothing for a link that is not active" do
      complete(session)
      link.update!(status: "archived", archived_at: Time.current)

      expect(section).to be_nil
      expect(response.body).not_to include("Fuerza A")
    end

    it "is 404 for another coach's client" do
      other = create(:coach_client, :active)

      get "/admin/panel/clients/#{other.id}"

      expect(response).to have_http_status(:not_found)
    end
  end
end
