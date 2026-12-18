# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanExports::Render do
  let(:export) { create(:plan_export) }

  before do
    create(:session, training_plan: create(:training_plan, user: export.coach_client.client, starts_on: export.starts_on))
  end

  it "stores the PDF and finishes the export" do
    described_class.call(export)

    expect(export.reload).to have_attributes(status: "succeeded", finished_at: be_present, downloadable?: true)
    expect(export.file.filename.to_s).to eq(export.filename)
  end

  it "starts over one whose worker died halfway" do
    export.update!(status: "running")

    expect(described_class.call(export)).to be_downloadable
  end

  it "leaves a finished or expired export alone" do
    expect(PlanPdf::Document).not_to receive(:call)

    expect(described_class.call(create(:plan_export, :failed)).status).to eq("failed")
    expect(described_class.call(create(:plan_export, expires_at: 1.minute.ago)).status).to eq("queued")
  end

  it "fails for good when the link ended or the plan was emptied" do
    Session.destroy_all
    expect(described_class.call(export)).to have_attributes(status: "failed", error_code: "nothing_planned")

    ended = create(:plan_export)
    ended.coach_client.update!(status: "archived")
    expect(described_class.call(ended)).to have_attributes(status: "failed", error_code: "client_not_active")
  end

  it "keeps no file when the export was finished or deleted meanwhile" do
    allow(PlanPdf::Renderer).to receive(:call) do
      PlanExport.where(id: export.id).update_all(status: "failed", error_code: "timed_out")
      "%PDF"
    end
    perform_enqueued_jobs { described_class.call(export) }
    expect(export.reload).to have_attributes(status: "failed", error_code: "timed_out")
    expect(ActiveStorage::Blob.count).to eq(0)

    gone = create(:plan_export, coach_client: export.coach_client)
    allow(PlanPdf::Renderer).to receive(:call) do
      PlanExport.where(id: gone.id).delete_all
      "%PDF"
    end
    perform_enqueued_jobs { expect { described_class.call(gone) }.to raise_error(ActiveRecord::RecordNotFound) }
    expect(ActiveStorage::Blob.count).to eq(0)
  end
end
