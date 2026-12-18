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
        expect(client.checkins.count).to be >= 5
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

  it "does nothing when there is no demo data" do
    expect { described_class.new.call }.not_to raise_error
  end
end
