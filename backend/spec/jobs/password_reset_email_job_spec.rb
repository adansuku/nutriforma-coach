# frozen_string_literal: true

require "rails_helper"

RSpec.describe PasswordResetEmailJob do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create(:user, email: "ana@test.com") }
  let(:deliveries) { ActionMailer::Base.deliveries }

  before { deliveries.clear }

  it "sends the link and stores only the token's digest" do
    described_class.perform_now("ana@test.com")

    token = deliveries.sole.text_part.body.to_s[/token=(\S+)/, 1]
    expect(deliveries.sole.to).to eq([ "ana@test.com" ])
    expect(user.reload.reset_password_token).to be_present
    expect(user.reset_password_token).not_to eq(token)
    expect(User.with_reset_password_token(token)).to eq(user)
  end

  it "finds the account whatever the case and the surrounding spaces" do
    described_class.perform_now("  ANA@Test.com ")

    expect(deliveries.sole.to).to eq([ "ana@test.com" ])
  end

  it "sends nothing for an unknown email" do
    expect { described_class.perform_now("nobody@test.com") }.not_to change(deliveries, :size)
  end

  it "sends nothing for a staff account: admins have their own recovery" do
    admin = create(:admin, email: "staff@test.com")

    expect { described_class.perform_now("staff@test.com") }.not_to change(deliveries, :size)
    expect(admin.reload.reset_password_token).to be_nil
  end

  it "checks the cooldown on the locked row, not on the copy loaded before another job sent" do
    stale = User.find(user.id)
    described_class.perform_now("ana@test.com")
    allow(User).to receive(:find_for_database_authentication).and_return(stale)

    expect { described_class.perform_now("ana@test.com") }.not_to change(deliveries, :size)
  end

  it "does not send a second email within a minute, and keeps the first link valid" do
    freeze_time
    described_class.perform_now("ana@test.com")
    first = user.reload.reset_password_token

    travel 59.seconds
    described_class.perform_now("ana@test.com")
    expect(deliveries.size).to eq(1)
    expect(user.reload.reset_password_token).to eq(first)

    travel 1.second
    described_class.perform_now("ana@test.com")
    expect(deliveries.size).to eq(2)
    expect(user.reload.reset_password_token).not_to eq(first)
  end

  it "sends on the retry after a failed delivery: the cooldown does not swallow it" do
    failing = true
    allow(PasswordResetMailer).to receive(:with).and_wrap_original do |original, **params|
      raise Net::ReadTimeout if failing

      original.call(**params)
    end

    expect { described_class.perform_now("ana@test.com") }.to raise_error(Net::ReadTimeout)
    expect(user.reload).to have_attributes(reset_password_token: nil, reset_password_sent_at: nil)

    failing = false
    described_class.perform_now("ana@test.com")
    expect(deliveries.size).to eq(1)
  end

  it "keeps the raw token out of every enqueued job" do
    perform_enqueued_jobs(only: described_class) { described_class.perform_later("ana@test.com") }

    expect(deliveries.size).to eq(1)
    expect(enqueued_jobs).to be_empty
    expect(performed_jobs.sole["arguments"]).to eq([ "ana@test.com" ])
  end

  it "keeps the email address out of the logs" do
    output = StringIO.new
    previous = ActiveJob::Base.logger
    ActiveJob::Base.logger = ActiveSupport::TaggedLogging.new(Logger.new(output))
    perform_enqueued_jobs(only: described_class) { described_class.perform_later("ana@test.com") }

    expect(output.string).to include("PasswordResetEmailJob")
    expect(output.string).not_to include("ana@test.com")
  ensure
    ActiveJob::Base.logger = previous
  end

  it "stops retrying after a few minutes" do
    expect(described_class.get_sidekiq_options).to include("retry" => 5)
  end
end
