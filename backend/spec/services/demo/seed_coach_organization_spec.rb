# frozen_string_literal: true

require "rails_helper"

# NUTRI-065: the demo coach organization behind `bin/rails demo:seed`.
RSpec.describe Demo::SeedCoachOrganization do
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
      expect_history
      expect_library
      expect_activity
    end

    def expect_team
      members = organization.memberships.includes(:user).to_h { |m| [ m.role, m.user.email ] }

      expect(members).to eq("owner" => "owner@demo.nutriforma.dev", "coach" => "coach@demo.nutriforma.dev",
                            "assistant" => "assistant@demo.nutriforma.dev")
    end

    def expect_clients
      links = organization.coach_clients

      expect(links.active.count).to eq(6)
      expect(links.invited.count).to eq(1)
      expect(links.active.map { |link| link.client.profile.sport })
        .to contain_exactly("trail", "road", "strength", "boxing", "padel", "hyrox")
      expect(links.active.map { |link| link.coach.email }.uniq)
        .to contain_exactly("owner@demo.nutriforma.dev", "coach@demo.nutriforma.dev")
      expect(CoachClientAssistant.where(coach_client_id: links.select(:id)).count).to be_positive
      expect(links.active.where(engine_plans: true).count).to eq(3)
    end

    def expect_history
      clients = organization.coach_clients.active.map(&:client)

      expect(TrainingPlan.where(user_id: clients).distinct.pluck(:origin)).to contain_exactly("engine", "coach")
      expect(NutritionPlan.where(user_id: clients).distinct.pluck(:origin)).to contain_exactly("engine", "coach")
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
      expect(Goal.count).to eq(2)
      expect(Phase.count).to be_positive
      weights = User.find_by!(email: Demo::Accounts.client_email(:trail)).measurements.order(:date).pluck(:weight)
      expect(weights).to eq(weights.sort.reverse)
      expect(weights.first - weights.last).to be_between(0.5, 3)
    end

    def expect_library
      expect(organization.exercises.count).to be >= 5
      expect(organization.recipes.count).to be >= 3
      expect(organization.exercises.published.count).to eq(organization.exercises.count)
      expect(organization.recipes.published.count).to eq(organization.recipes.count)
      expect(organization.blocks.group(:kind).count.keys)
        .to include("training_session", "training_week", "training_program", "meal", "nutrition_day", "nutrition_week")
      expect(organization.blocks.where(status: "draft")).to be_empty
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
      expect(conversations.count).to eq(6)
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
      expect(User.where(email: Demo::Accounts.seeded_emails).count).to eq(9)
    end
  end

  it "does nothing when there is no demo data" do
    expect { described_class.new.call }.not_to raise_error
  end
end
