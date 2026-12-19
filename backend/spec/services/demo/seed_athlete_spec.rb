# frozen_string_literal: true

require "rails_helper"

# NUTRI-030: the standalone demo athlete behind `bin/rails demo:seed`.
RSpec.describe Demo::SeedAthlete do
  # A method, not `let`: the second seed run replaces the user.
  def user = User.find_by!(email: Demo::Accounts.athlete_email)

  let(:wednesday_morning) { Time.zone.local(2026, 12, 16, 10) }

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
    expect(user.completions.where(kind: "exercise")).to be_present
    expect(user.notices.unread.where(created_at: ...4.days.ago)).to be_empty
    expect(ComplianceQuery.new(user).call[:streak]).to be_positive
  end

  it "swaps a dinner that has not been eaten yet for another dinner", :aggregate_failures do
    described_class.call(now: wednesday_morning)

    substitution = user.substitutions.sole
    meal = Meal.find(substitution.entity_id)
    expect(meal.type).to eq("dinner")
    expect(Recipe.find(substitution.new_id).tags).to include("dinner")
    expect(substitution.created_at).to be >= meal.nutrition_plan.created_at
    expect(user.completions.where(entity_id: meal.id)).to be_empty
  end

  it "marks only today's meals that are already due, and misses single meals, not whole days", :aggregate_failures do
    described_class.call(now: wednesday_morning)

    current = user.nutrition_plans.find_by!(starts_on: Date.new(2026, 12, 14))
    eaten = Meal.where(id: user.completions.where(kind: "meal", plan_id: current.id, day: 3).select(:entity_id))
    expect(eaten.pluck(:type)).to eq([ "breakfast" ])
    expect(user.completions.where(kind: "session", plan_id: user.training_plans.find_by!(week: 8).id).where(day: 3..)).to be_empty

    first = user.nutrition_plans.find_by!(week: 1)
    per_day = user.completions.where(kind: "meal", plan_id: first.id).group(:day).count
    expect(per_day.keys).to match_array(1..7)
    expect(per_day.values.sum).to be < first.meals.count
  end

  # NUTRI-115: the current week has just started or is about to end.
  { "a Monday just after midnight" => [ Date.new(2026, 12, 14), 0, 0 ],
    "a Sunday night" => [ Date.new(2026, 12, 20), 23, 4 ] }.each do |day, (date, hour, done)|
    it "builds the same weeks on #{day}, with only the past days of this one done", :aggregate_failures do
      described_class.call(now: date.in_time_zone.change(hour: hour, min: 30))

      expect([ user.training_plans.count, user.nutrition_plans.count, user.measurements.count ]).to eq([ 8, 8, 8 ])
      expect(user.checkins.order(:week).pluck(:week)).to eq((1..7).to_a)
      expect(user.substitutions.count).to eq(1)
      current = user.training_plans.find_by!(starts_on: date.beginning_of_week)
      expect(user.completions.where(kind: "session", plan_id: current.id).count).to eq(done)
      expect(user.session_feedbacks.where.not(comment: nil).distinct.pluck(:comment) - I18n.t("demo.sports.road").values).to eq([])
    end
  end

  it "does not block the coach demo after the athlete joined its organization", :aggregate_failures do
    organization = Demo::SeedCoachOrganization.call.organization
    described_class.call
    owner = organization.memberships.owners.first.user
    link = InviteClient.new(organization: organization, invited_by: owner, email: user.email).call
    link = AcceptClientInvitation.new(user: user, coach_client: link).call
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, performed_by: link.coach,
                             block: organization.blocks.find_by!(kind: "training_week", sport: "boxing"),
                             starts_on: Date.current.beginning_of_week, until_on: nil).call

    expect { Demo::ClearCoachOrganization.new.call }.not_to raise_error
    expect(User.exists?(email: Demo::Accounts.athlete_email)).to be(false)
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
