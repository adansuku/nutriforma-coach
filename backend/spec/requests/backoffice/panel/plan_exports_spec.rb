# frozen_string_literal: true

require "rails_helper"

# NUTRI-039: «Exportar PDF» of a client's plan in the coach panel: the dialog,
# the export's card, the file and who can reach them.
RSpec.describe "Coach panel plan exports", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:client) { create(:user, name: "Ana Martín") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:base) { "/admin/panel/clients/#{link.id}/plan_exports" }
  let(:monday) { Date.new(2026, 12, 14) }
  let(:frame) { { "Turbo-Frame" => "calendar_dialog" } }
  let(:sign_in_page) { "/admin/sign_in" }

  around { |example| travel_to(Time.zone.local(2026, 12, 18, 10)) { example.run } }

  def page
    Nokogiri::HTML(response.body)
  end

  def plan_week(user = client, starts_on: monday)
    plan = create(:training_plan, user: user, starts_on: starts_on)
    create(:session, training_plan: plan, day: 1, type: "strength", name: "Fuerza A")
  end

  def checked(name)
    page.at_css("#plan-export-form input[name='#{name}'][checked]")&.[]("value")
  end

  def enter_support
    sign_in create(:admin), scope: :admin
    post "/admin/organizations/#{organization.id}/support"
  end

  describe "who reaches it" do
    let(:export) { create(:plan_export, :ready, coach_client: link) }

    def requests(client_id: link.id, id: export.id)
      root = "/admin/panel/clients/#{client_id}/plan_exports"
      [ -> { get "#{root}/new" }, -> { post root, params: { period: "week" } },
        -> { get "#{root}/#{id}" }, -> { get "#{root}/#{id}/download" } ]
    end

    %i[owner coach assistant].each do |role|
      it "serves every route to the #{role} of the client" do
        plan_week
        create(:coach_client_assistant, coach_client: link, assistant: assistant)
        sign_in_coach(public_send(role))

        statuses = requests.map { |request| request.call && response.status }

        expect(statuses).to eq([ 200, 303, 200, 200 ])
        expect(link.plan_exports.where.not(id: export.id).sole.requested_by).to eq(public_send(role))
      end
    end

    it "is 404 out of reach: another coach, an unassigned assistant, another organization" do
      plan_week
      export
      outsiders = [ create(:membership, organization: organization).user, assistant, create(:membership, :owner).user ]

      outsiders.each do |user|
        sign_in_coach(user)
        expect { requests.each { |request| request.call && expect(response).to(have_http_status(:not_found)) } }
          .not_to change(PlanExport, :count)
        delete "/admin/sign_out"
      end
    end

    it "is closed to staff without support mode, and 404 in the support mode of another organization" do
      plan_week
      export
      sign_in create(:admin), scope: :admin
      expect do
        requests.each { |request| request.call && expect(response).to(redirect_to("/admin")) }
        post "/admin/organizations/#{create(:organization).id}/support"
        requests.each { |request| request.call && expect(response).to(have_http_status(:not_found)) }
      end.not_to change(PlanExport, :count)
    end

    it "is 404 for an export of another client, also one within reach" do
      mine = create(:coach_client, :active, organization: organization, coach: coach)
      sign_in_coach(coach)

      requests(client_id: mine.id).last(2).each do |request|
        request.call
        expect(response).to have_http_status(:not_found)
      end
    end

    it "sends a signed out visitor to sign in" do
      requests.each do |request|
        request.call
        expect(response).to redirect_to(sign_in_page)
      end
    end

    it "goes back to the client's file when the link is not active" do
      archived = create(:coach_client, :archived, organization: organization, coach: coach)
      invited = create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")
      sign_in_coach(coach)

      [ archived, invited ].each do |inactive|
        requests(client_id: inactive.id, id: create(:plan_export, :ready, coach_client: inactive).id).each do |request|
          expect { request.call }.not_to change(PlanExport, :count)
          expect(response).to redirect_to("/admin/panel/clients/#{inactive.id}")
        end
      end
    end
  end

  describe "entry points" do
    it "opens the dialog from the calendar, with its week and filter" do
      sign_in_coach(coach)

      get "/admin/panel/clients/#{link.id}/calendar", params: { date: "2026-12-21", filter: "nutrition" }

      button = page.at_css("#calendar-actions a#calendar-export-link")
      expect(button["href"]).to eq("#{base}/new?date=2026-12-21&filter=nutrition")
      expect(button["data-turbo-frame"]).to eq("calendar_dialog")
    end

    it "opens it from an active client's file, which has the dialog" do
      sign_in_coach(coach)

      get "/admin/panel/clients/#{link.id}"

      expect(page.at_css("a#client-export-link")["href"]).to eq("#{base}/new")
      expect(page.at_css("dialog#calendar-dialog turbo-frame#calendar_dialog")).to be_present
    end

    it "is not on the file of an invitation" do
      invited = create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")
      sign_in_coach(coach)

      get "/admin/panel/clients/#{invited.id}"

      expect(page.at_css("#client-export-link, #calendar-dialog")).to be_nil
    end
  end

  describe "the form" do
    before { sign_in_coach(coach) }

    it "offers the presets with their dates, in the dialog and as a page of its own" do
      get "#{base}/new", headers: frame

      expect(page.at_css("turbo-frame#calendar_dialog #plan-export-form")["action"]).to eq(base)
      expect(page.css("#plan-export-form input[name=period]").map { |input| input["value"] }).to eq(%w[week four_weeks custom])
      expect(page.css("#plan-export-form .calendar-option").map { |option| option.text.squish })
        .to match([ /14 – 20 de diciembre de 2026/, /14 de diciembre de 2026 – 10 de enero de 2027/, /92 días/ ])
      expect([ checked("period"), checked("include") ]).to eq(%w[week all])
      expect(page.at_css("nav")).to be_nil

      get "#{base}/new"

      expect(page.at_css("nav")).to be_present
      expect(page.at_css("a.panel-back")["href"]).to eq("/admin/panel/clients/#{link.id}")
    end

    it "starts from the week and filter on screen" do
      get "#{base}/new", params: { date: "2026-12-30", filter: "training" }

      expect([ checked("period"), checked("include") ]).to eq(%w[custom training])
      expect(page.at_css("#plan-export-from")["value"]).to eq("2026-12-28")
      expect(page.at_css("#plan-export-to")["value"]).to eq("2027-01-03")
    end

    it "answers 422 with the reason in the dialog, keeping what was typed" do
      plan_week
      [ [ { from: "2026-12-20", to: "2026-12-14" }, :to_before_from, {} ],
        [ { from: "", to: "2026-12-14" }, :invalid_dates, {} ],
        [ { from: "2026-12-14", to: "2027-06-01" }, :range_too_long, { max_days: 92 } ],
        [ { from: "2027-03-01", to: "2027-03-07" }, :nothing_planned, {} ] ].each do |dates, code, values|
        expect { post base, params: { period: "custom", include: "training", **dates }, headers: frame }
          .not_to change(PlanExport, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("turbo-frame#calendar_dialog [role=alert]").text).to eq(I18n.t("plan_pdf.errors.#{code}", **values))
        expect([ checked("period"), checked("include") ]).to eq(%w[custom training])
        expect(page.at_css("#plan-export-from")["value"]).to eq(dates[:from])
        expect(page.at_css("#plan-export-to")["value"]).to eq(dates[:to])
      end
    end

    it "refuses an unknown content and malformed values" do
      plan_week

      [ { period: "week", include: "recipes" }, { period: "custom", from: { a: "1" }, to: [ "x" ] } ].each do |params|
        post base, params: params
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe "creating one" do
    before { sign_in_coach(coach) }

    it "has this week's PDF ready at once" do
      plan_week

      expect { post base, params: { period: "week", include: "training" }, headers: frame }.not_to have_enqueued_job(PlanExportJob)

      export = link.plan_exports.sole
      expect(export).to have_attributes(status: "succeeded", starts_on: monday, ends_on: monday + 6, content: "training",
                                        requested_by: coach)
      expect(response).to redirect_to("#{base}/#{export.id}")
      get "#{base}/#{export.id}", headers: frame
      expect(page.at_css("#plan-export-card")["data-ai-generation-finished"]).to eq("true")
      expect(page.at_css("a#plan-export-open")["href"]).to eq("#{base}/#{export.id}/download")
    end

    it "queues 4 weeks, polls meanwhile and ends with the PDF and a notice that opens it" do
      plan_week

      expect { post base, params: { period: "four_weeks" } }.to have_enqueued_job(PlanExportJob)

      export = link.plan_exports.sole
      expect(export).to have_attributes(status: "queued", starts_on: monday, ends_on: monday + 27, content: "all")
      get "#{base}/#{export.id}"
      expect(page.at_css("turbo-frame#plan_export_#{export.id}")["data-controller"]).to eq("ai-generation-poll")
      expect(page.text).to include(I18n.t("backoffice.panel.plan_exports.show.pending_notice"))

      perform_enqueued_jobs(only: PlanExportJob)
      get "#{base}/#{export.id}", headers: { "Turbo-Frame" => "plan_export_#{export.id}" }
      expect(page.at_css("turbo-frame#plan_export_#{export.id}")["data-controller"]).to be_nil
      expect(page.at_css("a#plan-export-open")).to be_present

      get "/admin/panel/notices"
      expect(page.at_css("#notices li a")["href"]).to eq("#{base}/#{export.id}")
    end
  end

  describe "the card" do
    before { sign_in_coach(coach) }

    def card(export)
      get "#{base}/#{export.id}"
      page.at_css("#plan-export-card")
    end

    it "offers the file in another tab and as a download, outside Turbo" do
      export = create(:plan_export, :ready, coach_client: link)

      links = card(export).css("a")

      expect(links.map { |a| a["href"] }).to eq([ "#{base}/#{export.id}/download", "#{base}/#{export.id}/download?disposition=attachment" ])
      expect(links.map { |a| a["data-turbo"] }).to eq(%w[false false])
      expect([ links.first["target"], links.first["rel"] ]).to eq(%w[_blank noopener])
    end

    it "only promises a notice to who will get it" do
      stay = I18n.t("backoffice.panel.plan_exports.show.pending_stay")

      expect(card(create(:plan_export, coach_client: link, requested_by: owner)).text).to include(stay)
      create(:notification_preference, user: coach, kind: "plan_export_ready", channel: "in_app", enabled: false)
      expect(card(create(:plan_export, coach_client: link, requested_by: coach)).text).to include(stay)
    end

    it "says why there is no PDF and goes back to the form with the same choices" do
      dates = { coach_client: link, starts_on: monday, ends_on: monday + 27, content: "nutrition" }
      failed = create(:plan_export, :failed, **dates)
      expired = create(:plan_export, :ready, expires_at: 1.hour.ago, **dates)

      expect(card(failed).text).to include(I18n.t("plan_pdf.export_errors.render_failed"))
      expect(card(expired).text).to include(I18n.t("backoffice.panel.plan_exports.show.expired"))
      retry_link = page.at_css("a#plan-export-retry")
      expect(retry_link["data-turbo-frame"]).to eq("calendar_dialog")

      get retry_link["href"]
      expect([ checked("period"), checked("include") ]).to eq(%w[four_weeks nutrition])
    end
  end

  describe "the file" do
    before { sign_in_coach(coach) }

    it "is sent inline by default, named after the client, and never cached" do
      export = create(:plan_export, :ready, coach_client: link)

      get "#{base}/#{export.id}/download"

      expect(response.body).to start_with("%PDF")
      expect(response.media_type).to eq("application/pdf")
      expect(response.headers["Content-Disposition"]).to start_with("inline").and include("plan-ana-martin-2026-12-14.pdf")
      expect(response.headers["Cache-Control"]).to eq("no-store")

      get "#{base}/#{export.id}/download", params: { disposition: "attachment" }
      expect(response.headers["Content-Disposition"]).to start_with("attachment")
    end

    it "goes to the card while there is none" do
      [ create(:plan_export, coach_client: link), create(:plan_export, :failed, coach_client: link),
        create(:plan_export, :ready, coach_client: link, expires_at: 1.minute.ago) ].each do |export|
        get "#{base}/#{export.id}/download"
        expect(response).to redirect_to("#{base}/#{export.id}")
      end
    end
  end

  describe "support mode" do
    before { enter_support }

    it "exports without a requester, leaves a support event and promises no notice" do
      plan_week

      expect { post base, params: { period: "four_weeks" } }.to change(SupportEvent, :count).by(1)

      export = link.plan_exports.sole
      expect(export.requested_by).to be_nil
      expect(SupportEvent.find_by!(action: "create")).to have_attributes(action: "create", resource_type: "PlanExport", resource_id: export.id)
      get "#{base}/#{export.id}"
      expect(page.text).to include(I18n.t("backoffice.panel.plan_exports.show.pending_stay"))
      expect { perform_enqueued_jobs(only: PlanExportJob) }.not_to change(Notice, :count)
      expect(export.reload).to be_downloadable
      expect { get "#{base}/#{export.id}/download" }.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:ok)
    end

    it "leaves no event when it is refused" do
      expect { post base, params: { period: "week" } }.not_to change(SupportEvent, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "links an old notice to the client's file once its export is gone" do
    create(:notice, user: coach, kind: "plan_export_ready",
                    payload: { client_name: "Ana", coach_client_id: link.id, plan_export_id: SecureRandom.uuid })
    sign_in_coach(coach)

    get "/admin/panel/notices"

    expect(page.at_css("#notices li a")["href"]).to eq("/admin/panel/clients/#{link.id}")
  end
end
