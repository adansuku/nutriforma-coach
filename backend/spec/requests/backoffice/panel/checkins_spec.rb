# frozen_string_literal: true

require "rails_helper"

# NUTRI-061: the coach's check-in inbox and review in the web panel.
RSpec.describe "Coach panel check-ins", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Estudio Vidal") }
  let!(:owner) { create(:membership, :owner, organization: organization, created_at: 2.days.ago).user }
  let!(:coach) { create(:membership, organization: organization, role: "coach", created_at: 1.day.ago).user }
  let!(:assistant) { create(:membership, organization: organization, role: "assistant").user }
  let(:engine_plans) { true }
  let(:client) { create(:user, name: "Marta Ruiz") }
  let!(:link) { coached_link(engine_plans: engine_plans, organization: organization, coach: coach, client: client) }
  let!(:review) { pending_review(link) }
  let(:path) { "/admin/panel/checkins/#{review.id}" }

  def page
    Nokogiri::HTML(response.body)
  end

  def decide(decision, **params)
    patch path, params: { decision: decision, **params }
  end

  describe "inbox" do
    it "lists pending reviews first and decided ones after, with a nav badge" do
      done_link = coached_link(engine_plans: true, organization: organization, coach: coach,
                               client: create(:user, name: "Pablo Sanz"))
      done = pending_review(done_link)
      done.update!(status: "discarded", decided_at: Time.current, decided_by: coach)
      sign_in_coach(coach)

      get "/admin/panel/checkins"

      expect(response).to have_http_status(:ok)
      expect(page.at("#checkins-pending").text).to include("Marta Ruiz", "Bajar las calorías un 10 %")
      expect(page.at("#checkins-pending").text).not_to include("Pablo Sanz")
      expect(page.at("#checkins-recent").text).to include("Pablo Sanz", "Descartado")
      expect(page.css('a[aria-label="Check-ins (1 pendiente)"]')).not_to be_empty
    end

    it "shows the empty states" do
      review.destroy!
      sign_in_coach(coach)

      get "/admin/panel/checkins"

      expect(response.body).to include("Todo revisado", "Aquí verás los check-ins")
    end

    it "only shows what the role reaches" do
      other_coach = create(:membership, organization: organization, role: "coach").user

      [ [ owner, true ], [ coach, true ], [ other_coach, false ], [ assistant, false ] ].each do |user, sees|
        sign_in_coach(user)
        get "/admin/panel/checkins"

        expect(page.at("#checkins-pending").text.include?("Marta Ruiz")).to eq(sees), user.email
        reset!
      end
    end
  end

  describe "review page" do
    before { create(:measurement, user: client, date: Date.current, weight: 71.4) }

    it "shows the answers, trends, proposal and the decision form to the coach" do
      review.checkin.update!(digest_bloating: 2, digest_transit: 4, rpe: 8, discomfort: "Rodilla derecha")
      sign_in_coach(coach)

      get path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Marta Ruiz", "Rodilla derecha", "Moderada", "4, normal", "8 de 10", "71,4")
      expect(page.at("#engine-proposal").text).to include("Bajar las calorías un 10 %", "Engine note",
                                                         "Reducir el volumen de entreno un 30 %")
      expect(page.at("#decision-effect").text).to include("planes automáticos")
      expect(page.css("input[name=decision]").map { |input| input["value"] }).to eq(%w[apply modify discard])
      expect(page.at("input[name=kcal_pct]")["value"]).to eq("-10")
      expect(page.at("input[name=volume_pct]")["value"]).to eq("-30")
    end

    it "says so when the engine proposes nothing" do
      review.update!(rule: nil, delta_kcal: 0, delta_volume: 0, notes: nil)
      sign_in_coach(coach)

      get path

      expect(page.at("#engine-proposal").text).to include("Sin cambios propuestos")
      expect(response.body).to include("Aplicar sin cambios")
    end

    it "explains the next 7 days for a client the coach plans by hand" do
      link.update!(engine_plans: false)
      sign_in_coach(coach)

      get path

      expect(page.at("#decision-effect").text).to include("Planificas tú", I18n.l(Date.current + 7, format: :long))
    end

    it "is read only for an assigned assistant, who can't decide" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get path
      expect(response).to have_http_status(:ok)
      expect(page.at("#decision-read-only")).to be_present
      expect(page.at("input[name=decision]")).to be_nil

      decide("apply")
      expect(response).to have_http_status(:forbidden)
      expect(review.reload).to be_proposed
    end

    it "is a 404 out of reach: unassigned assistant, another coach, another organization" do
      other_coach = create(:membership, organization: organization, role: "coach").user
      outsider = create(:membership, :owner, organization: create(:organization)).user

      [ assistant, other_coach, outsider ].each do |user|
        sign_in_coach(user)
        get path
        expect(response).to have_http_status(:not_found), user.email
        decide("apply")
        expect(response).to have_http_status(:not_found), user.email
        reset!
      end
      expect(review.reload).to be_proposed
    end

    it "is a 404 once the client is unlinked" do
      link.update!(status: "archived", archived_at: Time.current)
      sign_in_coach(owner)

      get path

      expect(response).to have_http_status(:not_found)
    end

    it "sends a visitor to the sign in" do
      get path

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "deciding with automatic plans" do
    before { sign_in_coach(coach) }

    it "applies the proposal, regenerates and shows the outcome" do
      expect { decide("apply", comment: "Buen trabajo") }.to have_enqueued_job(RegenerateWeeklyPlansJob)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(path)
      expect(review.reload).to have_attributes(status: "applied", comment: "Buen trabajo", decided_by: coach)
      follow_redirect!
      expect(response.body).to include("generando su próxima semana con el ajuste")
      expect(page.at("#review-outcome").text).to include("Bajar las calorías un 10 %", "Buen trabajo")
      expect(page.at("input[name=decision]")).to be_nil
    end

    it "modifies with the coach's percentages" do
      decide("modify", kcal_pct: "-5", volume_pct: "-20")

      expect(review.reload.status).to eq("modified")
      expect(review.checkin.adjustment).to have_attributes(delta_kcal: -5, delta_volume: -0.2)
    end

    it "discards without an adjustment, also as the owner" do
      sign_in_coach(owner)

      decide("discard")

      expect(review.reload.status).to eq("discarded")
      expect(review.checkin.adjustment).to be_nil
      follow_redirect!
      expect(response.body).to include("próxima semana sin ajuste", "Descartado: sin ajuste")
    end

    it "keeps what was typed and explains an out of range value (422)" do
      decide("modify", kcal_pct: "-90", volume_pct: "-20", comment: "Ojo")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#decision-error").text).to include("entre -20 y 20")
      expect(page.at("input[name=kcal_pct]")["value"]).to eq("-90")
      expect(page.at("input[name=kcal_pct]")["aria-invalid"]).to eq("true")
      expect(page.at("input[value=modify]")["checked"]).to be_present
      expect(page.at("textarea[name=comment]").text.strip).to eq("Ojo")
      expect(review.reload).to be_proposed
    end

    it "rejects a missing decision, a malformed one and a long comment" do
      [ {}, { decision: { "x" => "y" } }, { decision: "apply", comment: "a" * 1001 } ].each do |params|
        patch path, params: params
        expect(response).to have_http_status(:unprocessable_content)
      end
      expect(review.reload).to be_proposed
    end

    it "refuses to decide twice" do
      decide("apply")
      decide("discard")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("#decision-error").text).to include("ya no está pendiente")
      expect(review.reload.status).to eq("applied")
    end
  end

  describe "deciding for a client the coach plans by hand" do
    let(:engine_plans) { false }

    before { sign_in_coach(coach) }

    it "changes the next 7 days and says what changed" do
      plan = create(:nutrition_plan, user: client, target_kcal: 2000, starts_on: Date.current + 1)
      create(:meal, nutrition_plan: plan, day: 1, servings: 1.0)

      decide("apply")

      expect(review.reload.calendar_operation).to be_present
      follow_redirect!
      expect(response.body).to include("Cambiado en los próximos 7 días: 1 comida")
      expect(page.at("#review-outcome").text).to include("Cambió su calendario")
    end

    it "says when there is no plan in the next 7 days" do
      decide("apply")

      expect(review.reload.status).to eq("applied")
      follow_redirect!
      expect(response.body).to include("no hay plan que cambiar en los próximos 7 días")
    end

    it "says the plan does not change for a proposal with no figures (injury)" do
      review.update!(rule: "R11", delta_kcal: 0, delta_volume: 0, notes: "Cuidado con la rodilla")
      plan = create(:nutrition_plan, user: client, starts_on: Date.current + 1)
      create(:meal, nutrition_plan: plan, day: 1, servings: 1.0)

      decide("apply")

      follow_redirect!
      expect(response.body).to include("su plan no cambia")
      expect(response.body).not_to include("no hay plan que cambiar")
    end

    it "shows the adjustment in the calendar history and undoes it from the panel" do
      plan = create(:nutrition_plan, user: client, target_kcal: 2000, starts_on: Date.current + 1)
      meal = create(:meal, nutrition_plan: plan, day: 1, servings: 2.0)
      decide("apply")

      get "/admin/panel/clients/#{link.id}/calendar/operations"
      expect(response.body).to include("Ajuste semanal", "1 elemento ajustado")

      post "/admin/panel/clients/#{link.id}/calendar/undo"

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include("Ajuste semanal deshecho")
      expect([ meal.reload.servings, plan.reload.target_kcal ]).to eq([ 2.0, 2000 ])
      get path
      expect(page.at("#review-outcome").text).to include("se deshizo")
    end

    it "says nothing changes on discard" do
      decide("discard")

      follow_redirect!
      expect(response.body).to include("Descartado: su plan no cambia")
    end
  end

  describe "staff support mode" do
    let(:admin) { create(:admin) }

    before do
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "decides with no author and audits the update" do
      decide("apply")

      expect(review.reload).to have_attributes(status: "applied", decided_by: nil)
      expect(SupportEvent.recent.first).to have_attributes(action: "update", resource_type: "CheckinReview",
                                                           resource_id: review.id, detail: "checkins#update")
      follow_redirect!
      expect(page.at("#review-outcome").text).to include("Soporte de Nutriforma")
    end

    it "records nothing when the decision is refused" do
      expect { decide("nope") }.not_to change(SupportEvent, :count)
    end
  end

  describe "links into the review" do
    before { sign_in_coach(coach) }

    it "from the dashboard" do
      get "/admin/panel"

      expect(page.css("#dashboard-checkins a").map { |a| a["href"] }).to eq([ path, "/admin/panel/checkins" ])
    end

    it "drops a decided check-in from the dashboard" do
      decide("discard")

      get "/admin/panel"

      expect(page.at("#dashboard-checkins").text).not_to include("Marta Ruiz")
    end

    it "from the client's file, with the review status" do
      get "/admin/panel/clients/#{link.id}"

      section = page.at("#ficha-checkins").parent
      expect(section.text).to include("Pendiente de revisión")
      expect(section.at("a[href='#{path}']").text.strip).to eq("Revisar")
    end
  end
end
