# frozen_string_literal: true

require "rails_helper"

RSpec.describe Notice do
  it "is valid with a known kind" do
    expect(build(:notice)).to be_valid
  end

  it "rejects an unknown kind" do
    expect(build(:notice, kind: "marketing")).not_to be_valid
  end

  it "accepts every declared kind" do
    expect(described_class::KINDS).to all(satisfy { |kind| build(:notice, kind: kind).valid? })
  end

  it "scopes unread and orders the latest first" do
    user = create(:user)
    old = create(:notice, user: user, created_at: 2.days.ago)
    read = create(:notice, user: user, read_at: Time.current, created_at: 1.day.ago)
    fresh = create(:notice, user: user)

    expect(user.notices.unread).to contain_exactly(old, fresh)
    expect(user.notices.latest.to_a).to eq([ fresh, read, old ])
  end

  it "marks read once and keeps the first read time" do
    notice = create(:notice)
    notice.mark_read!
    first = notice.read_at
    notice.mark_read!

    expect(notice.reload.read_at).to eq(first)
    expect(notice).to be_read
  end

  it "enforces dedupe_key uniqueness per user at the database" do
    user = create(:user)
    create(:notice, user: user, dedupe_key: "k")

    expect { create(:notice, user: user, dedupe_key: "k") }.to raise_error(ActiveRecord::RecordNotUnique)
    expect { create(:notice, dedupe_key: "k") }.not_to raise_error
  end

  it "is deleted with the user" do
    notice = create(:notice)
    expect { notice.user.destroy! }.to change(described_class, :count).by(-1)
  end
end
