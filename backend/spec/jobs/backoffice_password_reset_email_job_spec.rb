# frozen_string_literal: true

require "rails_helper"

# What it shares with PasswordResetEmailJob is covered there; here, who gets
# which email, and that the cooldown and the retry also apply.
RSpec.describe BackofficePasswordResetEmailJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:deliveries) { ActionMailer::Base.deliveries }
  let!(:member) { create(:membership, user: create(:user, :coach, email: "ana@test.com")).user }

  before { deliveries.clear }

  def body
    mail = deliveries.sole
    (mail.text_part || mail).body.to_s
  end

  it "sends a member the link to the panel, whatever the case and the spaces" do
    described_class.perform_now(" ANA@Test.com ")

    expect(deliveries.sole.to).to eq([ "ana@test.com" ])
    token = body[%r{http://example\.com/admin/reset_password\?token=(\S+)}, 1]
    expect(User.with_reset_password_token(token)).to eq(member)
  end

  it "sends staff Devise's own email" do
    admin = create(:admin, email: "staff@test.com")

    described_class.perform_now("staff@test.com")

    expect(deliveries.sole.to).to eq([ "staff@test.com" ])
    expect(body).to include("/admin/password/edit?reset_password_token=")
    expect(admin.reload.reset_password_token).to be_present
  end

  it "prefers the staff account when both have the email, as the sign-in does" do
    create(:admin, email: "ana@test.com")

    described_class.perform_now("ana@test.com")

    expect(body).to include("/admin/password/edit?reset_password_token=")
    expect(member.reload.reset_password_token).to be_nil
  end

  it "sends nothing to an athlete, to a coach without an organization or to an unknown email" do
    athlete = create(:user, email: "leo@test.com")
    create(:user, :coach, email: "solo@test.com")

    %w[leo@test.com solo@test.com nobody@test.com].each { |email| described_class.perform_now(email) }

    expect(deliveries).to be_empty
    expect(athlete.reload.reset_password_token).to be_nil
  end

  it "waits a minute between emails for members and staff" do
    create(:admin, email: "staff@test.com")
    freeze_time

    %w[ana@test.com staff@test.com].each do |email|
      deliveries.clear
      2.times { described_class.perform_now(email) }
      expect(deliveries.size).to eq(1)

      travel described_class::COOLDOWN
      described_class.perform_now(email)
      expect(deliveries.size).to eq(2)
    end
  end

  it "sends on the retry after a failed delivery" do
    failing = true
    allow(PasswordResetMailer).to receive(:with).and_wrap_original do |original, **params|
      raise Net::ReadTimeout if failing

      original.call(**params)
    end

    expect { described_class.perform_now("ana@test.com") }.to raise_error(Net::ReadTimeout)
    expect(member.reload.reset_password_token).to be_nil

    failing = false
    described_class.perform_now("ana@test.com")
    expect(deliveries.size).to eq(1)
  end

  it "keeps the raw token out of the queue, for members and staff" do
    create(:admin, email: "staff@test.com")
    emails = %w[ana@test.com staff@test.com]

    perform_enqueued_jobs(only: described_class) { emails.each { |email| described_class.perform_later(email) } }

    expect(deliveries.size).to eq(2)
    expect(enqueued_jobs).to be_empty
    expect(performed_jobs.flat_map { |job| job["arguments"] }).to eq(emails)
  end

  it "keeps the retry and log settings of the app's job" do
    expect(described_class.get_sidekiq_options).to include("retry" => 5)
    expect(described_class.log_arguments).to be(false)
  end
end
