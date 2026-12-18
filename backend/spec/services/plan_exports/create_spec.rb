# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanExports::Create do
  let(:link) { create(:coach_client, :active) }
  let(:monday) { Date.new(2026, 12, 14) }

  before do
    create(:session, training_plan: create(:training_plan, user: link.client, starts_on: monday), name: "Fuerza A")
  end

  def export(from: "2026-12-14", to: "2026-12-20", include: "all", requested_by: link.coach, **)
    described_class.call(link: link, requested_by: requested_by, from: from, to: to, include: include, **)
  end

  it "renders up to a week at once" do
    result = nil
    expect { result = export }.not_to have_enqueued_job(PlanExportJob)

    expect(result).to be_downloadable
    expect(result).to have_attributes(status: "succeeded", requested_by: link.coach, coach_client: link, starts_on: monday, ends_on: monday + 6,
                                      content: "all", error_code: nil)
    expect(result.file.content_type).to eq("application/pdf")
    expect(pdf_text(result.file.download)).to include("Fuerza A", link.client.name, link.organization.name)
    expect(Notice.count).to eq(0)
  end

  it "queues a longer range, with no requester in support mode" do
    result = nil
    expect { result = export(to: "2026-12-21", requested_by: nil, include: "training") }.to have_enqueued_job(PlanExportJob).once

    expect(result).to have_attributes(status: "queued", requested_by: nil, content: "training")
    expect(result.file).not_to be_attached
  end

  it "returns the identical export still on its way instead of queueing another" do
    first = export(to: "2027-01-10")

    expect { expect(export(to: "2027-01-10")).to eq(first) }.not_to have_enqueued_job(PlanExportJob)
    expect(export(to: "2027-01-11")).not_to eq(first)
    expect(export(to: "2027-01-10", include: "training")).not_to eq(first)
    expect(export(to: "2027-01-10", requested_by: nil)).not_to eq(first)
  end

  it "makes a new one when the last is already rendering: it may have read the plan before its last change" do
    first = export(to: "2027-01-10")
    first.update!(status: "running")

    expect { expect(export(to: "2027-01-10")).not_to eq(first) }.to have_enqueued_job(PlanExportJob)
  end

  it "makes a new one when the last finished or got stuck" do
    first = export(to: "2027-01-10")
    first.fail!("render_failed")
    second = export(to: "2027-01-10")
    second.update!(created_at: 2.hours.ago)

    expect([ first, second ]).not_to include(export(to: "2027-01-10"))
  end

  it "refuses, before writing anything, what can't be printed" do
    { { from: "x" } => "invalid_dates", { to: "2026-12-13" } => "to_before_from", { to: "2027-03-16" } => "range_too_long",
      { include: "diet" } => "invalid_include", { from: "2027-06-01", to: "2027-07-01" } => "nothing_planned",
      { include: "nutrition" } => "nothing_planned", { from: "" } => "invalid_dates" }.each do |params, code|
      expect { export(**params) }.to raise_error(PlanPdf::Error) { |error|
        expect(error).to have_attributes(code: code, message: I18n.t("plan_pdf.errors.#{code}", max_days: 92))
      }
    end
    expect(PlanExport.count).to eq(0)
  end

  it "accepts 92 days" do
    expect(export(to: "2027-03-15").status).to eq("queued")
  end

  it "refuses an invited or archived link" do
    invited = create(:coach_client)
    link.update!(status: "archived")

    [ invited, link ].each do |other|
      expect { described_class.call(link: other, requested_by: nil, from: "2026-12-14", to: "2026-12-20", include: "all") }
        .to raise_error(PlanPdf::Error) { |error| expect(error.code).to eq("client_not_active") }
    end
  end

  # The row is written before the job is queued: left as queued it would be
  # handed back, with nobody to render it, to every new try for an hour.
  it "comes back failed, reported and free to ask again when the job can't be queued" do
    allow(PlanExportJob).to receive(:perform_later).and_raise(Errno::ECONNREFUSED)
    expect(Sentry).to receive(:capture_exception).once.with(an_instance_of(Errno::ECONNREFUSED), hash_including(:extra))

    first = export(to: "2027-01-10")
    allow(PlanExportJob).to receive(:perform_later).and_call_original

    expect(first).to have_attributes(status: "failed", error_code: "render_failed")
    expect { expect(export(to: "2027-01-10")).not_to eq(first) }.to have_enqueued_job(PlanExportJob)
  end

  it "comes back failed, and reported, when the render breaks" do
    allow(PlanPdf::Renderer).to receive(:call).and_raise(RuntimeError, "boom")
    expect(Sentry).to receive(:capture_exception).with(an_instance_of(RuntimeError), hash_including(:extra))

    expect(export).to have_attributes(status: "failed", error_code: "render_failed")
  end
end
