# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanExport, type: :model do
  it { is_expected.to belong_to(:coach_client) }
  it { is_expected.to belong_to(:requested_by).class_name("User").optional }
  it { is_expected.to validate_inclusion_of(:status).in_array(described_class::STATUSES) }
  it { is_expected.to validate_inclusion_of(:content).in_array(%w[all training nutrition]) }

  it "expires after a week and refuses an inverted range" do
    expect(create(:plan_export).expires_at).to be_within(1.minute).of(7.days.from_now)
    expect(build(:plan_export, ends_on: Date.new(2026, 12, 13))).not_to be_valid
  end

  it "is downloadable only while succeeded, unexpired and with its file" do
    expect(create(:plan_export, :ready)).to be_downloadable
    expect(create(:plan_export, :ready, expires_at: 1.second.ago)).not_to be_downloadable
    expect(create(:plan_export, status: "succeeded")).not_to be_downloadable
    expect(create(:plan_export)).not_to be_downloadable
  end

  it "shows an expired one as expired and one nobody will finish as failed" do
    expect(build(:plan_export, created_at: 1.minute.ago)).to have_attributes(display_status: "queued", pending?: true, error_message: nil)
    expect(build(:plan_export, created_at: 2.hours.ago))
      .to have_attributes(display_status: "failed", pending?: false, error_message: I18n.t("plan_pdf.export_errors.timed_out"))
    expect(build(:plan_export, :failed, created_at: Time.current).error_message).to eq(I18n.t("plan_pdf.export_errors.render_failed"))
    expect(build(:plan_export, :ready, expires_at: 1.day.ago, created_at: 8.days.ago).display_status).to eq("expired")
  end

  it "waits longer than every retry of the job before giving one up" do
    waits = (1...BoundedRetries::ATTEMPTS).sum { |executions| ((executions**4) * 1.15) + 2 }

    expect(described_class::STALE_AFTER).to be > waits.seconds * 2
  end

  it "fails only an unfinished one" do
    expect(create(:plan_export).fail!("render_failed")).to have_attributes(status: "failed", error_code: "render_failed")
    expect(create(:plan_export, :ready).fail!("render_failed").status).to eq("succeeded")
  end

  it "names the file after the client and the first day" do
    link = create(:coach_client, :active, client: create(:user, name: "Íñigo Núñez"))
    expect(build(:plan_export, coach_client: link).filename).to eq("plan-inigo-nunez-2026-12-14.pdf")
    link.client.name = nil
    expect(build(:plan_export, coach_client: link).filename).to eq("plan-2026-12-14.pdf")
  end

  it "goes with its file when the link is destroyed" do
    export = create(:plan_export, :ready)
    blob = export.file.blob

    perform_enqueued_jobs { export.coach_client.destroy! }

    expect(described_class.exists?(export.id)).to be(false)
    expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
    expect(blob.service.exist?(blob.key)).to be(false)
  end
end
