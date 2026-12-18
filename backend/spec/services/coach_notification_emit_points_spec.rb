# frozen_string_literal: true

require "rails_helper"

# NUTRI-059: where the coach (and the coached athlete) are notified.
RSpec.describe "Coach notification emit points" do
  include ActiveJob::TestHelper
  include CalendarHelpers

  let(:organization) { create(:organization) }
  let(:link) { coached_link(engine_plans: true, organization: organization, client: create(:user, name: "Marta Ruiz")) }
  let(:coach) { link.coach }
  let(:client) { link.client }

  before { seed_catalog! }

  def mail_jobs
    enqueued_jobs.select { |job| job["job_class"] == "NoticeMailer::DeliveryJob" }
  end

  describe "a check-in of a coached client (acceptance)" do
    it "creates the in-app notice and the email for the coach" do
      checkin, = ProcessCheckin.new(client, { week: 1, adherence: 4, energy: 3, hunger: 3, sleep: 3 }).call

      notice = coach.notices.sole
      expect(notice).to have_attributes(kind: "checkin_received", dedupe_key: "checkin_received:#{checkin.id}")
      expect(notice.payload).to include("client_name" => "Marta Ruiz", "week" => 1, "checkin_id" => checkin.id)
      expect(mail_jobs.size).to eq(1)

      perform_enqueued_jobs(only: NoticeMailer::DeliveryJob)
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ coach.email ])
      expect(mail.subject).to eq("Marta Ruiz ha enviado su check-in")
    end

    it "honours the coach's preferences" do
      create(:notification_preference, user: coach, kind: "checkin_received", channel: "email", enabled: false)
      create(:notification_preference, user: coach, kind: "checkin_received", channel: "in_app", enabled: false)

      ProcessCheckin.new(client, { week: 1, adherence: 4, energy: 3, hunger: 3, sleep: 3 }).call

      expect(coach.notices).to be_empty
      expect(mail_jobs).to be_empty
    end

    it "notifies nobody for a solo athlete" do
      solo = create(:profile).user

      ProcessCheckin.new(solo, { week: 1, adherence: 4, energy: 3, hunger: 3, sleep: 3 }).call

      expect(Notice.where(kind: "checkin_received")).to be_empty
    end

    it "sends nothing when the check-in rolls back" do
      allow_any_instance_of(Checkin).to receive(:adjustment).and_raise(ActiveRecord::StatementInvalid) # rubocop:disable RSpec/AnyInstance

      expect { ProcessCheckin.new(client, { week: 1, adherence: 4 }).call }.to raise_error(ActiveRecord::StatementInvalid)
      expect(mail_jobs).to be_empty
      expect(Notice.count).to eq(0)
    end
  end

  describe SaveSessionFeedback do
    let(:session) { create(:session, training_plan: create(:training_plan, user: client), name: "Fuerza A") }

    it "notices session_completed to the coach, once per session" do
      2.times { described_class.new(client, session: session, status: "done", rpe: 7).call }

      notice = coach.notices.sole
      expect(notice).to have_attributes(kind: "session_completed", dedupe_key: "session_completed:#{session.id}")
      expect(notice.payload).to include("session_name" => "Fuerza A", "rpe" => 7)
    end

    it "notices session_skipped" do
      described_class.new(client, session: session, status: "skipped").call

      expect(coach.notices.sole.kind).to eq("session_skipped")
    end

    it "notices nobody for a solo athlete" do
      solo = create(:user)
      solo_session = create(:session, training_plan: create(:training_plan, user: solo))

      expect { described_class.new(solo, session: solo_session, status: "done").call }.not_to change(Notice, :count)
    end
  end

  describe "AcceptClientInvitation" do
    it "notices invitation_accepted to the coach" do
      inviter = create(:membership, organization: organization, role: "coach").user
      invitation = create(:coach_client, organization: organization, coach: inviter, email: "luis@test.com")
      user = create(:user, email: "luis@test.com", name: "Luis")

      AcceptClientInvitation.new(user: user, coach_client: invitation).call

      notice = inviter.notices.sole
      expect(notice).to have_attributes(kind: "invitation_accepted", dedupe_key: "invitation_accepted:#{invitation.id}")
      expect(notice.payload).to include("client_name" => "Luis", "client_id" => user.id)
    end
  end

  describe "Checkins::DecideReview" do
    it "adds a coach_comment notice for the client when there is a comment" do
      review = pending_review(link)

      Checkins::DecideReview.new(review: review, action: "apply", decided_by: coach, today: Date.new(2026, 1, 12),
                                 comment: "Muy bien").call

      notice = client.notices.find_by!(kind: "coach_comment")
      expect(notice.payload).to include("comment" => "Muy bien", "coach_id" => coach.id)
      expect(mail_jobs.size).to eq(1)
    end

    it "adds none without a comment" do
      Checkins::DecideReview.new(review: pending_review(link), action: "discard", decided_by: coach,
                                 today: Date.new(2026, 1, 12)).call

      expect(client.notices.where(kind: "coach_comment")).to be_empty
    end
  end

  describe "calendar services (coach plans for the client)" do
    let(:manual_link) { create(:coach_client, :active, organization: organization, coach: coach, engine_plans: false) }
    let(:manual_client) { manual_link.client }

    def plan_notices
      manual_client.notices.where(kind: %w[plan_assigned plan_updated])
    end

    it "notices plan_assigned when a block is applied, not on a dry run" do
      block = session_block(organization)
      apply = lambda do |dry_run|
        Calendar::ApplyBlock.new(organization: organization, coach_client: manual_link, block: block, performed_by: coach,
                                 starts_on: Date.new(2027, 1, 4), dry_run: dry_run).call
      end

      apply.call(true)
      expect(plan_notices).to be_empty

      apply.call(false)
      expect(plan_notices.sole).to have_attributes(kind: "plan_assigned")
      expect(plan_notices.sole.payload).to include("coach_id" => coach.id)
    end

    it "notices plan_updated for a session edit, at most once an hour" do
      plan = create(:training_plan, user: manual_client)
      session = create(:session, training_plan: plan)
      edit = lambda do |name|
        Calendar::EditSession.new(organization: organization, coach_client: manual_link, session: session,
                                  attributes: { name: name }).call
      end

      edit.call("A")
      edit.call("B")

      expect(plan_notices.sole.kind).to eq("plan_updated")
    end

    it "notices plan_updated for a meal edit" do
      meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: manual_client))

      Calendar::EditMeal.new(organization: organization, coach_client: manual_link, meal: meal,
                             attributes: { servings: 2 }).call

      expect(plan_notices.sole.kind).to eq("plan_updated")
    end
  end
end

RSpec.describe "Injury reported", type: :request do
  let(:link) { create(:coach_client, :active) }
  let(:client) { link.client }

  before { create(:profile, user: client) }

  it "notices injury_reported to the coach" do
    post "/v1/profiles/injuries", params: { injury: { area: "rodilla", note: "dolor" } },
                                   headers: auth_header_for(client), as: :json

    expect(response).to have_http_status(:created)
    notice = link.coach.notices.sole
    expect(notice.kind).to eq("injury_reported")
    expect(notice.payload).to include("area" => "rodilla", "client_id" => client.id)
  end
end
