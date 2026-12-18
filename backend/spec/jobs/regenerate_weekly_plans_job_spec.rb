# frozen_string_literal: true

require "rails_helper"

RSpec.describe RegenerateWeeklyPlansJob do
  before { seed_catalog! }

  describe "reason: checkin (default)" do
    it "generates the next week's plans applying the latest adjustment's deltas" do
      profile = create(:profile)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call
      checkin = create(:checkin, user: profile.user, week: 1)
      create(:adjustment, checkin: checkin, delta_kcal: -10, delta_volume: -0.3)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(2)
      expect(profile.user.training_plans.maximum(:week)).to eq(2)
    end

    it "generates week 1 from scratch when there is no plan and no check-in yet" do
      profile = create(:profile)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "generates a plain next week when the check-in produced no adjustment" do
      profile = create(:profile)
      previous = GenerateNutritionPlan.new(profile.user, week: 1).call
      create(:checkin, user: profile.user, week: 1) # no associated adjustment

      described_class.perform_now(profile.user.id)

      plan = profile.user.nutrition_plans.find_by(week: 2)
      expect(plan.target_kcal).to eq(previous.target_kcal)
    end

    it "is idempotent: running it twice for the same state does not duplicate the week" do
      profile = create(:profile)
      checkin = create(:checkin, user: profile.user, week: 1)
      create(:adjustment, checkin: checkin, delta_kcal: -10, delta_volume: -0.3)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call

      described_class.perform_now(profile.user.id)

      expect do
        described_class.perform_now(profile.user.id)
      end.not_to change { profile.user.nutrition_plans.count }
      expect do
        described_class.perform_now(profile.user.id)
      end.not_to change { profile.user.training_plans.count }
    end

    it "does nothing for a user with no profile" do
      user = create(:user)

      expect { described_class.perform_now(user.id) }.not_to raise_error
    end
  end

  describe "retries (NUTRI-039)" do
    it "keeps planning the week after its check-in when a newer one arrived before the retry" do
      profile = create(:profile)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      checkin = create(:checkin, user: profile.user, week: 1)
      allow(GenerateTrainingPlan).to receive(:new).and_raise(Errno::ECONNRESET)
      described_class.perform_now(profile.user.id, checkin_id: checkin.id)
      create(:checkin, user: profile.user, week: 2)
      allow(GenerateTrainingPlan).to receive(:new).and_call_original

      perform_enqueued_jobs

      expect(profile.user.nutrition_plans.pluck(:week)).to contain_exactly(1, 2)
      expect(profile.user.training_plans.pluck(:week)).to contain_exactly(2)
    end

    it "retries a failure and reports it once when it never works" do
      user = create(:profile).user
      allow(GenerateNutritionPlan).to receive(:new).and_raise(Errno::ECONNRESET)
      expect(Sentry).to receive(:capture_exception)
        .once.with(an_instance_of(Errno::ECONNRESET), hash_including(tags: { job: "RegenerateWeeklyPlansJob" }))

      perform_enqueued_jobs { described_class.perform_later(user.id) }

      expect(GenerateNutritionPlan).to have_received(:new).exactly(5).times
      expect(user.notices.where(kind: "plan_generated")).to be_empty
    end

    it "drops the job of a deleted account without retrying" do
      expect { described_class.perform_now(SecureRandom.uuid) }.not_to have_enqueued_job
    end
  end

  describe "reason: profile_changed (NUTRI-023 calendar)" do
    include ActiveSupport::Testing::TimeHelpers

    it "keeps the current week's starts_on, so the plan calendar does not shift" do
      profile = create(:profile)
      travel_to(Time.utc(2026, 12, 14, 10)) do
        GenerateNutritionPlan.new(profile.user, week: 1).call
        GenerateTrainingPlan.new(profile.user, week: 1).call
      end

      travel_to(Time.utc(2026, 12, 16, 10)) { described_class.perform_now(profile.user.id, reason: "profile_changed") }

      expect(profile.user.training_plans.sole.starts_on).to eq(Date.new(2026, 12, 14))
      expect(profile.user.nutrition_plans.sole.starts_on).to eq(Date.new(2026, 12, 14))
    end
  end

  describe "reason: injury_changed" do
    it "regenerates only the current training plan, excluding the injured zone" do
      profile = create(:profile, equipment: "gym")
      create(:injury, profile: profile, area: "rodilla") # maps to legs
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call # before the injury would be read here in a real flow

      described_class.perform_now(profile.user.id, reason: "injury_changed")

      plan = profile.user.training_plans.find_by(week: 1)
      exercise_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
      leg_exercise_ids = Exercise.where(muscle_group: "legs").pluck(:id)
      expect(exercise_ids & leg_exercise_ids).to be_empty
      expect(profile.user.nutrition_plans.count).to eq(1) # nutrition untouched
    end
  end

  describe "reason: profile_changed" do
    it "regenerates both plans for the current week in place" do
      profile = create(:profile)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call

      expect do
        described_class.perform_now(profile.user.id, reason: "profile_changed")
      end.not_to change { profile.user.nutrition_plans.count }
      expect do
        described_class.perform_now(profile.user.id, reason: "profile_changed")
      end.not_to change { profile.user.training_plans.count }
    end
  end

  # NUTRI-049: a coach's client in a sport the engine doesn't plan keeps
  # getting nutrition, never a made-up training plan, and the job never
  # raises (Sidekiq would retry an event that can't succeed).
  describe "with a coached client in a sport the engine doesn't plan" do
    let(:profile) { create(:profile, sport: "boxing") }

    before { create(:coach_client, :active, client: profile.user, engine_plans: true) }

    it "regenerates nutrition but skips training on a check-in" do
      expect { described_class.perform_now(profile.user.id) }.not_to raise_error

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans).to be_empty
    end

    it "regenerates nutrition but skips training on a profile change" do
      expect { described_class.perform_now(profile.user.id, reason: "profile_changed") }.not_to raise_error

      expect(profile.user.nutrition_plans.count).to eq(1)
      expect(profile.user.training_plans).to be_empty
    end

    it "does nothing on an injury change" do
      expect { described_class.perform_now(profile.user.id, reason: "injury_changed") }.not_to raise_error

      expect(profile.user.training_plans).to be_empty
    end
  end

  describe "with a coach-less athlete in a sport the engine doesn't plan (NUTRI-108)" do
    let(:profile) { create(:profile, sport: "padel") }

    %w[checkin profile_changed injury_changed].each do |reason|
      it "generates the generic strength plan on #{reason}" do
        described_class.perform_now(profile.user.id, reason: reason)

        sessions = profile.user.training_plans.sole.sessions
        expect(sessions.map(&:type).uniq).to eq([ "strength" ])
      end
    end
  end

  describe "coach-managed clients (NUTRI-044)" do
    let(:profile) { create(:profile) }

    it "does nothing for a client whose coach has the engine off" do
      create(:coach_client, :active, client: profile.user)

      %w[checkin profile_changed injury_changed].each do |reason|
        described_class.perform_now(profile.user.id, reason: reason)
      end

      expect(profile.user.nutrition_plans.count + profile.user.training_plans.count).to eq(0)
    end

    it "regenerates as usual when the coach enabled the engine" do
      create(:coach_client, :active, client: profile.user, engine_plans: true)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "regenerates as usual once the link is archived (unlinked or archived by the coach)" do
      create(:coach_client, :active, :archived, client: profile.user)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "regenerates as usual while an invitation to the user is only pending (only an active link counts)" do
      create(:coach_client, email: profile.user.email)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
    end
  end

  # NUTRI-048 review regression: a coach laid weeks on the calendar while the
  # engine was off (origin "coach", week = creation ordinal 2 and 3), then
  # turned the engine on. The engine regenerates the week that is current by
  # date and never overwrites (or destroys completed rows of) a coach plan.
  describe "with coach plans laid ahead and the engine turned on (NUTRI-048)" do
    include ActiveSupport::Testing::TimeHelpers
    include CalendarHelpers

    let(:organization) { create(:organization) }
    let(:coach) { create(:membership, organization: organization, role: "coach").user }
    let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
    let(:user) { link.client }
    let(:monday) { Date.new(2027, 1, 4) }
    let(:coach_plans) { user.training_plans.where(origin: "coach").order(:week) }

    def coach_session_ids
      Session.where(training_plan: coach_plans).order(:id).pluck(:id)
    end

    before do
      create(:profile, user: user)
      travel_to(Time.utc(2027, 1, 4, 10)) do
        link.update!(engine_plans: true)
        described_class.perform_now(user.id) # engine week 1, starts on monday
        link.update!(engine_plans: false)
      end
      strength = session_block(organization, name: "Fuerza")
      week = training_week(organization, { 0 => strength, 3 => strength })
      Calendar::ApplyBlock.new(organization: organization, coach_client: link, performed_by: coach,
                               block: training_program(organization, [ week, week ]), starts_on: monday + 7).call
      done = Session.where(training_plan: coach_plans.last).order(:day).first
      create(:completion, user: user, kind: "session", entity_id: done.id, plan_id: done.training_plan_id)
      link.update!(engine_plans: true)
    end

    it "has the setup of the review: engine week 1, coach weeks 2 and 3" do
      expect(user.training_plans.order(:week).pluck(:week, :origin, :starts_on))
        .to eq([ [ 1, "engine", monday ], [ 2, "coach", monday + 7 ], [ 3, "coach", monday + 14 ] ])
    end

    it "regenerates the current engine week on a profile change and leaves the coach weeks alone" do
      engine_plan = user.training_plans.find_by!(week: 1)
      engine_session_ids = engine_plan.sessions.pluck(:id)
      coach_ids = coach_session_ids
      completed = Completion.where(user: user).pluck(:entity_id)

      travel_to(Time.utc(2027, 1, 6, 10)) { described_class.perform_now(user.id, reason: "profile_changed") }

      expect(coach_session_ids).to eq(coach_ids)
      expect(coach_ids.size).to eq(4)
      expect(Session.where(id: completed)).to exist
      expect(engine_plan.reload.sessions.pluck(:id)).not_to match_array(engine_session_ids)
      expect(user.training_plans.count).to eq(3)
    end

    it "skips the current week when a coach wrote it, without raising" do
      coach_ids = coach_session_ids
      engine_ids = Session.joins(:training_plan).where(training_plans: { user_id: user.id, origin: "engine" }).pluck(:id)

      travel_to(Time.utc(2027, 1, 19, 10)) do
        expect { described_class.perform_now(user.id, reason: "profile_changed") }.not_to raise_error
        expect { described_class.perform_now(user.id, reason: "injury_changed") }.not_to raise_error
      end

      expect(coach_session_ids).to eq(coach_ids)
      expect(Session.joins(:training_plan).where(training_plans: { user_id: user.id, origin: "engine" }).pluck(:id))
        .to match_array(engine_ids)
    end

    it "skips a check-in's next week when it is a coach week, and still generates the other plan" do
      coach_ids = coach_session_ids
      create(:checkin, user: user, week: 1)

      travel_to(Time.utc(2027, 1, 10, 10)) { expect { described_class.perform_now(user.id) }.not_to raise_error }

      expect(coach_session_ids).to eq(coach_ids)
      expect(user.training_plans.find_by!(week: 2).origin).to eq("coach")
      expect(user.nutrition_plans.find_by!(week: 2).origin).to eq("engine")
    end
  end
end

RSpec.describe RegenerateWeeklyPlansJob, "for a given check-in (NUTRI-061)" do
  let(:user) { create(:user) }
  let!(:older) { create(:checkin, user: user, week: 1) }

  before do
    create(:profile, user: user)
    create(:checkin, user: user, week: 4)
    allow(GenerateNutritionPlan).to receive(:new).and_return(instance_double(GenerateNutritionPlan, call: nil))
    allow(GenerateTrainingPlan).to receive_messages(plannable?: false)
  end

  it "targets that check-in's next week" do
    create(:adjustment, checkin: older, delta_kcal: -10)

    described_class.perform_now(user.id, checkin_id: older.id)

    expect(GenerateNutritionPlan).to have_received(:new).with(user, week: 2, delta_kcal_pct: -0.1)
  end

  it "does nothing when the check-in is gone" do
    described_class.perform_now(user.id, checkin_id: SecureRandom.uuid)

    expect(GenerateNutritionPlan).not_to have_received(:new)
  end
end
