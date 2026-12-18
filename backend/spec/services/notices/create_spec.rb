# frozen_string_literal: true

require "rails_helper"

RSpec.describe Notices::Create do
  let(:user) { create(:user) }

  it "creates a notice with kind and payload" do
    notice = described_class.new(user: user, kind: "plan_generated", payload: { week: 3 }).call

    expect(notice).to have_attributes(user: user, kind: "plan_generated", payload: { "week" => 3 }, read_at: nil)
  end

  it "is idempotent per user when a dedupe_key is given" do
    first = described_class.new(user: user, kind: "checkin_pending", payload: { week: 2 }, dedupe_key: "k").call

    expect { described_class.new(user: user, kind: "checkin_pending", dedupe_key: "k").call }
      .not_to change(Notice, :count)
    expect(described_class.new(user: user, kind: "checkin_pending", dedupe_key: "k").call).to eq(first)
  end

  it "does not share dedupe keys across users" do
    described_class.new(user: user, kind: "checkin_pending", dedupe_key: "k").call

    expect { described_class.new(user: create(:user), kind: "checkin_pending", dedupe_key: "k").call }
      .to change(Notice, :count).by(1)
  end

  it "creates every call without a dedupe_key" do
    expect { 2.times { described_class.new(user: user, kind: "plan_adjusted_injury").call } }
      .to change(Notice, :count).by(2)
  end

  it "returns the existing notice when a concurrent insert wins the race" do
    existing = create(:notice, user: user, dedupe_key: "k")
    service = described_class.new(user: user, kind: "plan_generated", dedupe_key: "k")
    allow(service).to receive(:find_existing).and_return(nil, existing)

    expect(service.call).to eq(existing)
  end

  it "rejects an unknown kind" do
    expect { described_class.new(user: user, kind: "bogus").call }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
