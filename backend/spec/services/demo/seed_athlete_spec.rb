# frozen_string_literal: true

require "rails_helper"

# NUTRI-030: the standalone demo athlete behind `bin/rails demo:seed`.
RSpec.describe Demo::SeedAthlete do
  # A method, not `let`: the second seed run replaces the user.
  def user = User.find_by!(email: Demo::Accounts.athlete_email)

  before { seed_catalog! }

  it "builds eight weeks of use through the real services", :aggregate_failures do
    described_class.call

    expect(user.active_coach_link).to be_nil
    expect(user.memberships).to be_empty
    expect(user.measurements.count).to eq(8)
    expect(user.checkins.count).to eq(7)
    expect(user.checkins.map(&:adjustment).compact).to be_present
    expect(user.training_plans.count).to eq(8)
    expect(user.nutrition_plans.count).to eq(8)
    expect(user.training_plans.distinct.pluck(:origin)).to eq([ "engine" ])
    expect(user.profile.goals.where(status: "active").first.target_date).to be > Time.zone.today
    expect(user.completions.where(kind: "session")).to be_present
    expect(user.completions.where(kind: "meal")).to be_present
    expect(user.substitutions.count).to eq(1)
    expect(ComplianceQuery.new(user).call[:streak]).to be_positive
  end

  it "is idempotent and leaves every other user alone", :aggregate_failures do
    other = create(:user)
    described_class.call
    first = [ user.measurements.count, user.checkins.count, user.completions.count, User.count ]

    described_class.call

    expect([ user.measurements.count, user.checkins.count, user.completions.count, User.count ]).to eq(first)
    expect(User.exists?(other.id)).to be(true)
  end

  it "is blocked in production" do
    allow(Rails.env).to receive(:production?).and_return(true)

    expect { described_class.call }.to raise_error(Demo::Error)
  end
end
