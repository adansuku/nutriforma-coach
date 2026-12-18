# frozen_string_literal: true

require "rails_helper"

RSpec.describe Notify do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  def notify(kind = "checkin_received", **options)
    described_class.call(user: user, kind: kind, payload: { client_name: "Marta" }, **options)
  end

  def pref(kind, channel, enabled)
    create(:notification_preference, user: user, kind: kind, channel: channel, enabled: enabled)
  end

  it "creates the in-app notice and enqueues the email with the defaults of a coach kind" do
    expect { notify(dedupe_key: "k1") }.to have_enqueued_job(NoticeMailer::DeliveryJob).once

    expect(user.notices.sole).to have_attributes(kind: "checkin_received", dedupe_key: "k1",
                                                 payload: { "client_name" => "Marta" })
  end

  it "keeps the current behaviour of NUTRI-029 kinds: in-app only" do
    expect { notify("plan_generated") }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)

    expect(user.notices.sole.kind).to eq("plan_generated")
  end

  it "skips the in-app notice when that channel is off" do
    pref("checkin_received", "in_app", false)

    expect(notify).to be_nil
    expect(user.notices).to be_empty
    expect(enqueued_jobs.count { |job| job["job_class"] == "NoticeMailer::DeliveryJob" }).to eq(1)
  end

  it "skips the email when that channel is off" do
    pref("checkin_received", "email", false)

    expect { notify }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
    expect(user.notices.count).to eq(1)
  end

  it "sends the email when an athlete kind is switched on" do
    pref("plan_generated", "email", true)

    expect { notify("plan_generated") }.to have_enqueued_job(NoticeMailer::DeliveryJob)
  end

  it "does nothing when every channel is off" do
    NotificationCatalog::CHANNELS.each { |channel| pref("checkin_received", channel, false) }

    expect { notify }.not_to have_enqueued_job
    expect(user.notices).to be_empty
  end

  it "does not repeat the notice nor the email with the same dedupe key" do
    notify(dedupe_key: "once")

    expect { notify(dedupe_key: "once") }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
    expect(user.notices.count).to eq(1)
  end

  it "does not repeat the email with the same dedupe key when in-app is off" do
    pref("checkin_received", "in_app", false)

    expect { notify(dedupe_key: "daily") }.to have_enqueued_job(NoticeMailer::DeliveryJob).once
    expect { notify(dedupe_key: "daily") }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
    expect(user.notices).to be_empty
    expect(NotificationDelivery.where(user: user).pluck(:dedupe_key)).to eq([ "daily" ])
  end

  it "does not email again when in-app is switched off after the notice went out" do
    notify(dedupe_key: "once")
    pref("checkin_received", "in_app", false)

    expect { notify(dedupe_key: "once") }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
  end

  it "does not email again when in-app is switched on after an email-only delivery" do
    preference = pref("checkin_received", "in_app", false)
    notify(dedupe_key: "once")
    preference.update!(enabled: true)

    expect { notify(dedupe_key: "once") }.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
    expect(user.notices.count).to eq(1)
  end

  it "records no delivery when neither email nor push is on" do
    pref("checkin_received", "in_app", false)
    pref("checkin_received", "email", false)

    notify(dedupe_key: "quiet")

    expect(NotificationDelivery.count).to eq(0)
  end

  it "calls the push hook only when push is on" do
    allow(Notify::PushChannel).to receive(:deliver)

    notify
    expect(Notify::PushChannel).not_to have_received(:deliver)

    pref("checkin_received", "push", true)
    notify
    expect(Notify::PushChannel).to have_received(:deliver).with(user, "checkin_received", { "client_name" => "Marta" })
  end

  it "ignores unknown kinds and a missing user" do
    expect(notify("bogus")).to be_nil
    expect(described_class.call(user: nil, kind: "checkin_received")).to be_nil
    expect(Notice.count).to eq(0)
  end

  it "enqueues the email after the caller's transaction commits only" do
    expect do
      ActiveRecord::Base.transaction do
        notify
        raise ActiveRecord::Rollback
      end
    end.not_to have_enqueued_job(NoticeMailer::DeliveryJob)
  end

  describe Notify::PushChannel do
    it "only logs" do
      allow(Rails.logger).to receive(:info)

      described_class.deliver(user, "checkin_received", {})

      expect(Rails.logger).to have_received(:info).with(/push pending.*checkin_received/)
    end
  end

  describe Notify::ToCoach do
    let(:link) { create(:coach_client, :active) }
    let(:client) { link.client }

    it "notifies the coach of the active link with the client in the payload" do
      described_class.call(client: client, kind: "checkin_received", payload: { week: 2 }, dedupe_key: "d")

      notice = link.coach.notices.sole
      expect(notice.payload).to include("week" => 2, "client_id" => client.id, "coach_client_id" => link.id,
                                        "client_name" => (client.name.presence || client.email))
    end

    it "does nothing for a client without an active coach" do
      link.update!(status: "archived", archived_at: Time.current)

      expect { described_class.call(client: client, kind: "checkin_received") }.not_to change(Notice, :count)
    end
  end

  describe Notify::ToClient do
    it "notifies the client with the coach in the payload" do
      link = create(:coach_client, :active)

      described_class.call(link: link, kind: "plan_assigned", dedupe_key: "d")

      expect(link.client.notices.sole.payload).to include("coach_id" => link.coach_id)
    end
  end
end
