# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanExportJob do
  let(:link) { create(:coach_client, :active, client: create(:user, name: "Carla")) }
  let(:export) { create(:plan_export, coach_client: link, requested_by: link.coach) }

  before do
    create(:membership, organization: link.organization, user: link.coach, role: "coach")
    create(:session, training_plan: create(:training_plan, user: link.client, starts_on: export.starts_on))
  end

  it "renders the PDF and tells who asked for it, once and without an email" do
    expect { 2.times { described_class.perform_now(export.id) } }.not_to have_enqueued_mail

    expect(export.reload).to be_downloadable
    notice = link.coach.notices.sole
    expect(notice).to have_attributes(kind: "plan_export_ready", payload: {
      "client_id" => link.client_id, "client_name" => "Carla", "coach_client_id" => link.id, "plan_export_id" => export.id
    })
    expect(NoticeText.new(notice.kind, notice.payload).title).to eq("El PDF de Carla está listo")
  end

  it "emails it when the coach turned that on" do
    create(:notification_preference, user: link.coach, kind: "plan_export_ready", channel: "email", enabled: true)

    expect { described_class.perform_now(export.id) }.to have_enqueued_mail(NoticeMailer, :notice)
  end

  it "tells nobody in support mode, nor someone who lost access to the client" do
    described_class.perform_now(create(:plan_export, coach_client: link, requested_by: nil).id)
    outsider = create(:membership, organization: link.organization, role: "assistant").user
    described_class.perform_now(create(:plan_export, coach_client: link, requested_by: outsider).id)

    expect(Notice.count).to eq(0)
  end

  it "does nothing with a finished, expired or deleted export" do
    failed = create(:plan_export, :failed, coach_client: link, requested_by: link.coach)
    expired = create(:plan_export, :ready, coach_client: link, requested_by: link.coach, expires_at: 1.hour.ago)

    expect { [ failed.id, expired.id, SecureRandom.uuid ].each { |id| described_class.perform_now(id) } }.not_to have_enqueued_job
    expect(Notice.count).to eq(0)
    expect(failed.reload.status).to eq("failed")
  end

  it "retries an error and still delivers" do
    calls = 0
    allow(PlanPdf::Renderer).to receive(:call).and_wrap_original do |original, *args|
      (calls += 1) < 3 ? raise("boom") : original.call(*args)
    end

    perform_enqueued_jobs { described_class.perform_later(export.id) }

    expect(calls).to eq(3)
    expect(export.reload).to be_downloadable
    expect(link.coach.notices.count).to eq(1)
  end

  it "marks the export failed and reports it when it runs out of attempts" do
    allow(PlanPdf::Renderer).to receive(:call).and_raise(RuntimeError, "boom")
    expect(Sentry).to receive(:capture_exception)
      .once.with(an_instance_of(RuntimeError), hash_including(tags: { job: "PlanExportJob" }, extra: hash_including(arguments: [ export.id ])))

    perform_enqueued_jobs { described_class.perform_later(export.id) }

    expect(PlanPdf::Renderer).to have_received(:call).exactly(5).times
    expect(export.reload).to have_attributes(status: "failed", error_code: "render_failed")
    expect(Notice.count).to eq(0)
  end
end
