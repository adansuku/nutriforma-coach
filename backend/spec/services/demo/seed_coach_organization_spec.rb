# frozen_string_literal: true

require "rails_helper"

# NUTRI-065: the demo coach organization behind `bin/rails demo:seed`.
RSpec.describe Demo::SeedCoachOrganization do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { Organization.find_by!(name: Demo::Accounts.organization_name) }
  let(:tracked_models) do
    [ User, Organization, Membership, Invitation, CoachClient, CoachClientAssistant, Profile, Goal, Phase, Injury,
      TrainingPlan, Session, NutritionPlan, Meal, Completion, SessionFeedback, Measurement, Checkin, Adjustment,
      CheckinReview, CalendarOperation, Conversation, Message, Notice, Block, BlockSlot, Exercise, Recipe, RecipeFood ]
  end

  def counts
    tracked_models.to_h { |model| [ model.name, model.count ] }
  end

  before { seed_catalog! }

  # One seed per example is slow (the whole history runs through the real
  # services), so the structure checks share a single run.
  describe "the organization", :aggregate_failures do
    it "builds the team, the clients, their history, the library and the activity" do
      described_class.call

      expect_team
      expect_clients
      expect_plans
      expect_history
      expect_texts_of_each_sport
      expect_library
      expect_activity
    end

    # NUTRI-115: the history ends in the middle of a week that has just
    # started or is about to end. `now` goes through the timeline: the seed
    # moves the clock itself, which does not nest in travel_to.
    { "on a Monday just after midnight" => [ 2026, 12, 14, 0, 30 ],
      "on a Sunday night" => [ 2026, 12, 20, 23, 30 ] }.each do |day, time|
      it "has the same shape when seeded #{day}" do
        now = Time.zone.local(*time)
        allow(Demo::Timeline).to receive(:new).and_wrap_original { |original, clock| original.call(clock, now: now) }
        described_class.call

        travel_to(now) do
          expect_clients
          expect_plans
          expect_history
          expect_texts_of_each_sport
          expect_activity
          expect_current_week
        end
      end
    end

    # This week is planned, only its past days are lived and the check-ins
    # waiting for the coach are this week's.
    def expect_current_week
      monday = Date.current.beginning_of_week
      links = organization.coach_clients.active
      clients = links.map(&:client)
      plans = TrainingPlan.where(user_id: clients, starts_on: monday)
      pending = CheckinReview.where(coach_client_id: links.select(:id)).proposed.map(&:checkin)

      expect(plans.count).to eq(7)
      expect(NutritionPlan.where(user_id: clients, starts_on: monday).count).to eq(7)
      expect(Completion.where(kind: "session", plan_id: plans.select(:id)).where(day: Date.current.cwday..)).to be_empty
      expect(Completion.where(kind: "session", plan_id: plans.select(:id)).exists?).to be(!Date.current.monday?)
      expect(pending.map { |checkin| [ checkin.date, checkin.week ] }).to eq([ [ Date.current, Demo::Timeline::WEEKS ] ] * 3)
      expect(Checkin.where(user_id: clients).group(:user_id, :week).count.values).to all(eq(1))
      expect([ Completion, SessionFeedback, Checkin, Message, Notice ].filter_map { |model| model.maximum(:created_at) }.max)
        .to be <= Time.current
      expect { ClientInactivityJob.perform_now }.not_to change(Notice.where(kind: "client_inactive"), :count)
    end

    def expect_team
      members = organization.memberships.includes(:user).to_h { |m| [ m.role, m.user.email ] }

      expect(members).to eq("owner" => "owner@demo.nutriforma.dev", "coach" => "coach@demo.nutriforma.dev",
                            "assistant" => "assistant@demo.nutriforma.dev")
    end

    def expect_clients
      links = organization.coach_clients

      expect(links.active.count).to eq(7)
      expect(links.invited.count).to eq(1)
      expect(links.active.map { |link| link.client.profile.sport })
        .to contain_exactly("gym", "gym", "padel", "padel", "boxing", "hyrox", "trail")
      sports_by_coach = links.active.group_by { |link| link.coach.email }
                             .transform_values { |own| own.map { |link| link.client.profile.sport } }
      expect(sports_by_coach).to match("owner@demo.nutriforma.dev" => contain_exactly("gym", "padel"),
                                       "coach@demo.nutriforma.dev" => contain_exactly("gym", "padel", "boxing", "hyrox", "trail"))
      expect(links.active.map { |link| link.client.name }.uniq.size).to eq(7)
      expect(CoachClientAssistant.where(coach_client_id: links.select(:id)).count).to be_positive
      expect(links.active.where(engine_plans: true)).to be_empty
    end

    # NUTRI-115: every training plan is the week of a Nutriforma template of
    # the client's sport, for their level and days.
    def expect_plans
      used = organization.coach_clients.active.map do |link|
        client = link.client
        definition = Demo::Accounts::CLIENTS.find { |c| Demo::Accounts.client_email(c[:key]) == client.email }
        sessions = Session.joins(:training_plan).where(training_plans: { user_id: client.id })
        templates = Block.where(id: sessions.select(:source_block_id).distinct)

        expect(client.training_plans.count).to eq(Demo::Accounts::PLAN_WEEKS), client.email
        expect(sessions.where(source_block_id: nil)).to be_empty
        expect(templates).to all(have_attributes(organization_id: nil, catalog_key: be_present))
        expect(Sport.content_keys(client.profile.sport)).to include(*templates.map(&:sport).uniq)
        expect(sessions.group(:training_plan_id).count.values.uniq).to eq([ client.profile.days_per_week ]), client.email
        definition[:template]
      end
      expect(used.uniq.size).to eq(7)
    end

    def expect_history
      clients = organization.coach_clients.active.map(&:client)

      expect(TrainingPlan.where(user_id: clients).distinct.pluck(:origin)).to eq([ "coach" ])
      expect(NutritionPlan.where(user_id: clients).distinct.pluck(:origin)).to eq([ "coach" ])
      expect(CalendarOperation.where(organization_id: organization.id, kind: "apply")).to be_present
      expect(Session.where(origin: "coach").where.not(source_block_id: nil)).to be_present
      clients.each do |client|
        expect(client.training_plans.count).to be >= 5
        expect(client.measurements.count).to eq(6)
        expect(client.measurements.minimum(:date)).to be <= Date.current - 35
        expect(client.completions.where(kind: "session")).to be_present
        expect(client.checkins.count).to be >= 3
      end
      expect(Adjustment.count).to be_positive
      expect(SessionFeedback.where(skipped: true)).to be_present
      expect(SessionFeedback.where.not(rpe: nil)).to be_present
      expect(Goal.pluck(:event_type)).to contain_exactly("competition", "competition", "half_marathon")
      expect(Injury.pluck(:area)).to eq([ "codo" ])
      expect(Checkin.where.not(discomfort: nil).count).to eq(2)
      expect(Phase.count).to be_positive
      weights = User.find_by!(email: Demo::Accounts.client_email(:trail)).measurements.order(:date).pluck(:weight)
      expect(weights).to eq(weights.sort.reverse)
      expect(weights.first - weights.last).to be_between(0.5, 3)
    end

    # NUTRI-115: not only runners' words.
    def expect_texts_of_each_sport
      comments = SessionFeedback.where.not(comment: nil).joins("JOIN profiles ON profiles.user_id = session_feedbacks.user_id")
                                .distinct.pluck("profiles.sport", :comment)
      expect(comments.map(&:first).uniq).to match_array(%w[gym padel boxing hyrox trail])
      expect(comments).to all(satisfy { |sport, text| I18n.t("demo.sports.#{sport}").value?(text) })
    end

    def expect_library
      expect(organization.exercises.count).to be >= 5
      expect(organization.recipes.count).to be >= 3
      expect(organization.exercises.published.count).to eq(organization.exercises.count)
      expect(organization.recipes.published.count).to eq(organization.recipes.count)
      expect(organization.blocks.group(:kind).count.keys)
        .to include("training_session", "training_week", "training_program", "meal", "nutrition_day", "nutrition_week")
      expect(organization.blocks.where(status: "draft")).to be_empty
      expect(organization.blocks.where(kind: %w[training_week training_program]).group(:sport).count)
        .to eq("gym" => 2, "boxing" => 2, "padel" => 2, "hyrox" => 2)
      expect(organization.exercises.distinct.pluck(:sport)).to match_array(%w[gym boxing padel hyrox trail])
      expect(organization.recipes.first.recipe_foods).to be_present
    end

    def expect_activity
      link_ids = organization.coach_clients.select(:id)
      reviews = CheckinReview.where(coach_client_id: link_ids)
      conversations = Conversation.where(coach_client_id: link_ids)
      coach_ids = User.where(email: %w[owner@demo.nutriforma.dev coach@demo.nutriforma.dev]).select(:id)
      notices = Notice.where(user_id: coach_ids).for_coach

      expect(reviews.proposed.count).to eq(3)
      expect(reviews.decided.pluck(:status).uniq).to include("applied", "modified", "discarded")
      expect(conversations.count).to eq(7)
      expect(conversations.map { |c| c.messages.count }).to all(be_positive)
      expect(Message.where(conversation_id: conversations.select(:id)).count).to be >= 10
      expect(conversations.sum { |c| c.unread_count(:coach) }).to be_positive
      expect(conversations.sum { |c| c.unread_count(:client) }).to be_positive
      expect(notices.pluck(:kind).uniq).to include("checkin_received", "session_completed", "message_new", "client_inactive")
      expect(notices.unread).to be_present
      expect(notices.where.not(read_at: nil)).to be_present
    end
  end

  it "is idempotent: a second run leaves the same rows" do
    described_class.call
    first = counts
    emails = User.where(email: Demo::Accounts.all_emails).pluck(:email).sort

    described_class.call

    expect(counts).to eq(first)
    expect(User.where(email: Demo::Accounts.all_emails).pluck(:email).sort).to eq(emails)
    expect(Organization.where(name: Demo::Accounts.organization_name).count).to eq(1)
  end

  it "raises the inactivity notice the daily job would, once" do
    described_class.call
    notices = Notice.where(kind: "client_inactive")
    quiet = User.find_by!(email: Demo::Accounts.client_email(:hyrox))

    expect(notices.sole.payload).to include("client_id" => quiet.id, "days" => be >= 8)
    expect(quiet.checkins.maximum(:date)).to be <= Date.current - 8
    expect { ClientInactivityJob.perform_now }.not_to change(notices, :count)
  end

  it "never touches other users, organizations or the catalog" do
    other_org = create(:organization, name: "Club Norte")
    other_coach = create(:membership, :owner, organization: other_org).user
    other_link = create(:coach_client, :active, organization: other_org, coach: other_coach)
    other_exercise = create(:exercise, :private_item, organization: other_org)
    solo = create(:user, email: "someone@demo.nutriforma.dev")
    before_state = [ User.pluck(:id, :updated_at), Exercise.global.count, Recipe.global.count, Food.count ]

    2.times { described_class.call }

    expect(User.where(id: [ other_coach.id, other_link.client_id, solo.id ]).count).to eq(3)
    expect(other_org.reload.coach_clients.active.count).to eq(1)
    expect(other_exercise.reload).to be_persisted
    expect([ Exercise.global.count, Recipe.global.count, Food.count ]).to eq(before_state.drop(1))
    expect(before_state.first - User.pluck(:id, :updated_at)).to be_empty
  end

  it "sends no email or push, leaves the job adapter as it found it and restores the real clock" do
    adapter = ActiveJob::Base.queue_adapter

    expect { described_class.call }.not_to have_enqueued_job

    expect(ActiveJob::Base.queue_adapter).to equal(adapter)
    expect(ActionMailer::Base.deliveries).to be_empty
    expect(Time.current).to be_within(1.minute).of(Time.zone.now)
    expect(Notice.maximum(:created_at)).to be <= Time.current
    expect(Notice.minimum(:created_at)).to be < 5.weeks.ago
  end

  it "loads the catalog when it is empty" do
    BlockRecipe.delete_all # the global templates' (NUTRI-114)
    RecipeFood.delete_all
    Recipe.delete_all

    expect { described_class.call }.not_to raise_error
    expect(Recipe.global.published).to be_present
  end

  # NUTRI-115: the plans need the week templates of Nutriforma.
  describe "a missing week template" do
    let(:template) { Block.global.find_by!(catalog_key: "boxing-advanced-week") }

    before { template.update!(status: "draft") }

    it "loads the catalog again" do
      expect { described_class.call }.not_to raise_error
      expect(template.reload.status).to eq("published")
    end

    it "fails naming it when the catalog does not have it, with the previous demo untouched", :aggregate_failures do
      stub_const("Catalog::ContentFiles::ROOT", Catalog::ContentFiles::ROOT.join("none"))
      owner = create(:user, :coach, email: Demo::Accounts.team_email(:owner))

      expect { described_class.call }.to raise_error(Demo::Error, /boxing-advanced-week/)
      expect(User.exists?(owner.id)).to be(true)
      expect(Organization.where(name: Demo::Accounts.organization_name)).to be_empty
    end
  end

  it "keeps the previous demo when the rebuild fails halfway" do
    owner = create(:membership, :owner, user: create(:user, :coach, email: Demo::Accounts.team_email(:owner))).user
    allow(Demo::AddActivity).to receive(:new).and_raise(Demo::Error, "boom")

    expect { described_class.call }.to raise_error(Demo::Error, "boom")
    expect(User.exists?(owner.id)).to be(true)
    expect(owner.organizations).to be_present
  end

  # NUTRI-115: clients of earlier versions of the demo, engine-planned.
  describe "retired demo clients" do
    let!(:owner) { create(:membership, :owner, user: create(:user, :coach, email: Demo::Accounts.team_email(:owner))).user }
    let!(:retired) do
      Demo::Accounts.retired_client_emails.zip(%w[road strength]).map do |email, sport|
        retired_client(email, sport)
      end
    end

    # Linked to the old demo organization, with engine plans, a decided
    # check-in and a conversation.
    def retired_client(email, sport)
      user = create(:profile, user: create(:user, email: email), sport: sport).user
      link = create(:coach_client, :active, organization: owner.organizations.sole, coach: owner, client: user, engine_plans: true)
      GenerateTrainingPlan.new(user).call
      GenerateNutritionPlan.new(user).call
      _checkin, _adjustment, review = ProcessCheckin.new(user, { week: 1, date: Date.current, weight: 70, energy: 3 }).call
      Checkins::DecideReview.new(review: review, action: "modify", decided_by: owner, today: Date.current, kcal_pct: -5).call
      Messages::Send.new(conversation: Conversation.for_link(link), sender: owner, body: "Hola").call
      user
    end

    def history
      retired.map { |user| [ user.reload.training_plans.ids, user.nutrition_plans.ids, user.checkins.ids, user.profile.id ] }
    end

    it "keeps their accounts and plans in the rebuild, twice, without their link to the old organization", :aggregate_failures do
      before = history

      2.times { described_class.call }

      expect(history).to eq(before)
      expect(CoachClient.where(client: retired)).to be_empty
      expect(organization.coach_clients.active.count).to eq(7)
    end

    it "removes them with the explicit demo:clear", :aggregate_failures do
      Demo::ClearCoachOrganization.new(retired: true).call

      expect(User.where(id: retired.map(&:id))).to be_empty
      expect(User.where(email: Demo::Accounts.team_emails)).to be_empty
    end
  end

  describe "environments" do
    it "is blocked in production" do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))

      expect { described_class.call }
        .to raise_error(Demo::Error, I18n.t("demo.errors.blocked_in_production"))
      expect(User.where(email: Demo::Accounts.all_emails)).to be_empty
    end

    it "is allowed in production-mode staging" do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))
      stub_const("ENV", ENV.to_h.merge("APP_ENV" => "staging"))

      expect { Demo::Guard.call! }.not_to raise_error
    end
  end
end

RSpec.describe Demo::ClearCoachOrganization do
  before { seed_catalog! }

  it "removes only the demo organization and demo users" do
    other = create(:user, email: "other@demo.nutriforma.dev")
    Demo::SeedCoachOrganization.call

    described_class.new.call

    expect(Organization.where(name: Demo::Accounts.organization_name)).to be_empty
    expect(User.where(email: Demo::Accounts.all_emails)).to be_empty
    expect(User.find(other.id)).to be_present
    expect(Recipe.global.published).to be_present
    expect(Exercise.where.not(organization_id: nil)).to be_empty
  end

  describe "after the demo has been used" do
    let(:organization) { Organization.find_by!(name: Demo::Accounts.organization_name) }

    before { Demo::SeedCoachOrganization.call }

    # Joins through the pending invitation (or a new one) and gets a week of
    # the demo library in the calendar.
    def join_and_plan(email)
      user = create(:user, email: email)
      link = organization.coach_clients.invited.find_by(email: email) ||
             InviteClient.new(organization: organization, invited_by: organization.memberships.owners.first.user,
                              email: email).call
      link = AcceptClientInvitation.new(user: user, coach_client: link).call
      Calendar::ApplyBlock.new(organization: organization, coach_client: link, performed_by: link.coach,
                               block: organization.blocks.find_by!(kind: "training_week", sport: "boxing"),
                               starts_on: Date.current.beginning_of_week, until_on: nil).call
      user
    end

    it "removes private foods, a renamed organization and the invited client's account", :aggregate_failures do
      food = create(:food, organization: organization)
      invited = join_and_plan(Demo::Accounts.pending_invitation_email)
      id = organization.id
      organization.update!(name: "Renamed in the demo")

      described_class.new.call

      expect(Organization.exists?(id)).to be(false)
      expect(Food.exists?(food.id)).to be(false)
      expect(User.exists?(invited.id)).to be(false)
    end

    it "leaves alone another organization with the same name" do
      twin = create(:membership, :owner, organization: create(:organization, name: organization.name)).organization

      described_class.new.call

      expect(Organization.where(name: twin.name)).to contain_exactly(twin)
    end

    # NUTRI-114
    it "removes the copies of templates and keeps the templates, also in someone else's plan", :aggregate_failures do
      owner = organization.memberships.owners.first.user
      outsider = create(:user, email: "outsider@example.com")
      link = create(:coach_client, :active, organization: organization, coach: owner, client: outsider)
      program = Block.global.find_by!(kind: "training_program")
      day = Block.global.find_by!(kind: "nutrition_day")
      Blocks::DuplicateBlock.call(program, organization: organization, user: owner)
      Blocks::ScaleBlock.call(day, organization: organization, user: owner, target_kcal: 2000)
      Calendar::ApplyBlock.new(organization: organization, coach_client: link, performed_by: owner, block: program,
                               starts_on: Date.current.beginning_of_week).call
      dump = -> { [ Block, BlockSlot, BlockExercise, BlockRecipe ].map { |model| model.order(:id).map(&:attributes) } }
      id = organization.id

      described_class.new.call

      expect(Organization.exists?(id)).to be(false)
      expect(Block.where.not(organization_id: nil)).to be_empty
      sessions = Session.joins(:training_plan).where(training_plans: { user_id: outsider.id })
      expect(sessions.pluck(:source_block_id)).to be_present.and all(be_in(Block.global.ids))
      left = dump.call
      seed_catalog!
      expect(dump.call).to eq(left)
    end

    it "refuses, removing nothing, when someone outside the demo has its library in their plan", :aggregate_failures do
      outsider = join_and_plan("outsider@example.com")

      expect { described_class.new.call }.to raise_error(Demo::Error, /outsider@example\.com/)

      expect(outsider.training_plans.count).to be_positive
      expect(organization.reload.blocks).to be_present
      expect(User.where(email: Demo::Accounts.seeded_emails).count).to eq(10)
    end
  end

  it "does nothing when there is no demo data" do
    expect { described_class.new.call }.not_to raise_error
  end
end
