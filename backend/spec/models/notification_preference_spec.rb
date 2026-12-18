# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotificationPreference do
  let(:user) { create(:user) }

  it "validates kind, channel and uniqueness per user" do
    expect(build(:notification_preference, kind: "bogus")).not_to be_valid
    expect(build(:notification_preference, channel: "sms")).not_to be_valid
    create(:notification_preference, user: user)
    expect(build(:notification_preference, user: user)).not_to be_valid
    expect(build(:notification_preference, user: user, channel: "push")).to be_valid
  end

  it "resolves the default when nothing is stored and the stored value otherwise" do
    expect(described_class.enabled?(user, "checkin_received", "email")).to be(true)
    create(:notification_preference, user: user, kind: "checkin_received", channel: "email", enabled: false)
    create(:notification_preference, user: user, kind: "checkin_received", channel: "push", enabled: true)

    expect(described_class.enabled?(user, "checkin_received", "email")).to be(false)
    expect(described_class.enabled?(user, "checkin_received", "push")).to be(true)
    expect(described_class.enabled?(create(:user), "checkin_received", "email")).to be(true)
  end

  it "resolves a whole table of kinds" do
    create(:notification_preference, user: user, kind: "plan_assigned", channel: "email", enabled: false)

    table = described_class.resolve(user, %w[plan_assigned plan_generated])

    expect(table["plan_assigned"]).to eq("in_app" => true, "email" => false, "push" => false)
    expect(table["plan_generated"]).to eq("in_app" => true, "email" => false, "push" => false)
  end

  it "is removed with the user" do
    create(:notification_preference, user: user)

    expect { user.destroy! }.to change(described_class, :count).by(-1)
  end
end
