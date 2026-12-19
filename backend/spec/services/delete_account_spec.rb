# frozen_string_literal: true

require "rails_helper"

# NUTRI-034: hard deletion of an account leaves no orphans and no FK violation.
RSpec.describe DeleteAccount do
  subject(:service) { described_class.new(user: user, password: password) }

  let(:password) { "password123" }
  let(:user) { create(:user, :coach) }

  # A user with data in every feature that references users: as an athlete
  # (plans, check-ins, feedback, favourites, notices, link, conversation),
  # as a coach/owner (organization, clients, invitations, reviews, calendar
  # operations) and as the author of library content.
  def build_rich_user(user) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    organization = create(:organization)
    create(:membership, organization: organization, user: user, role: "owner")
    create(:membership, organization: organization, role: "owner") # a second owner keeps the org alive

    profile = create(:profile, user: user)
    create(:injury, profile: profile)
    goal = create(:goal, profile: profile)
    create(:phase, goal: goal)
    plan = create(:training_plan, user: user, phase: goal.phases.first)
    session = create(:session, training_plan: plan)
    create(:session_exercise, session: session)
    nutrition = create(:nutrition_plan, user: user)
    create(:meal, nutrition_plan: nutrition)
    checkin = create(:checkin, user: user)
    create(:adjustment, checkin: checkin)
    create(:measurement, user: user)
    create(:substitution, user: user)
    create(:completion, user: user)
    create(:session_feedback, user: user)
    create(:notice, user: user)
    create(:notification_preference, user: user)
    NotificationDelivery.create!(user: user, dedupe_key: "k1")
    create(:library_favorite, user: user)

    as_client = create(:coach_client, :active, organization: organization, client: user)
    conversation = create(:conversation, coach_client: as_client)
    create(:message, conversation: conversation, sender: user)
    create(:message, conversation: conversation)
    create(:checkin_review, checkin: checkin, coach_client: as_client, decided_by: user)

    create(:plan_export, coach_client: as_client)
    create(:plan_export, coach_client: create(:coach_client, :active, organization: organization), requested_by: user)

    as_coach = create(:coach_client, :active, organization: organization, coach: user)
    coach_conversation = create(:conversation, coach_client: as_coach)
    create(:message, conversation: coach_conversation, sender: user)
    create(:coach_client_assistant, coach_client: as_coach)
    create(:coach_client, organization: organization, invited_by: user, coach: create(:user, :coach))
    create(:coach_client_assistant, coach_client: create(:coach_client, :active, organization: organization),
                                    assistant: user)

    create(:invitation, organization: organization, invited_by: user)
    create(:invitation, :accepted, organization: organization, accepted_by: user) if Invitation.method_defined?(:accepted_by)

    operation = create_operation(organization, client: user, performed_by: user)
    create_operation(organization, client: as_coach.client, performed_by: user, reapplied_from: operation)
    create_operation(organization, client: create(:user), performed_by: create(:user), reapplied_from: operation)

    create(:block, organization: organization, created_by: user)
    create(:exercise, created_by: user)
    create(:recipe, created_by: user)
    create(:food, created_by: user)
    create(:image_style, organization: organization, created_by: user)
    create(:ai_generation, organization: organization, user: user)
    create(:image_generation, user: user)
  end

  def create_operation(organization, client:, performed_by:, reapplied_from: nil)
    CalendarOperation.create!(organization: organization, client: client, performed_by: performed_by,
                              kind: reapplied_from ? "reapply" : "apply", reapplied_from: reapplied_from, payload: {})
  end

  def fk_columns_to(table)
    ActiveRecord::Base.connection.tables.flat_map do |name|
      ActiveRecord::Base.connection.foreign_keys(name).select { |fk| fk.to_table == table }
                        .map { |fk| [ name, fk.column ] }
    end
  end

  # FK columns to users that no row of the rich user populates: the spec would
  # prove nothing for them.
  def unpopulated(tables, user_id)
    tables.reject do |table, column|
      ActiveRecord::Base.connection.select_value(
        "SELECT COUNT(*) FROM #{table} WHERE #{column} = #{ActiveRecord::Base.connection.quote(user_id)}"
      ).to_i.positive?
    end
  end

  def orphans
    connection = ActiveRecord::Base.connection
    connection.tables.flat_map do |name|
      connection.foreign_keys(name).filter_map do |fk|
        quoted = connection.quote_table_name(name)
        count = connection.select_value(
          "SELECT COUNT(*) FROM #{quoted} c LEFT JOIN #{connection.quote_table_name(fk.to_table)} p " \
          "ON c.#{connection.quote_column_name(fk.column)} = p.#{connection.quote_column_name(fk.primary_key)} " \
          "WHERE c.#{connection.quote_column_name(fk.column)} IS NOT NULL AND p.#{connection.quote_column_name(fk.primary_key)} IS NULL"
        ).to_i
        "#{name}.#{fk.column}" if count.positive?
      end
    end
  end

  describe "#call" do
    it "deletes the user and every row that references them, with no orphans left" do
      build_rich_user(user)
      user_id = user.id
      tables = fk_columns_to("users")
      expect(unpopulated(tables, user_id)).to be_empty

      expect { service.call }.to change(User, :count).by(-1)

      expect(User.exists?(user_id)).to be(false)
      expect(tables.reject { |table, column| unpopulated([ [ table, column ] ], user_id).any? }).to be_empty
      expect(orphans).to be_empty
    end

    # NUTRI-114: templates belong to nobody, their copies to the organization.
    it "keeps the templates they used and the organization's copies, without author" do
      organization = create(:membership, :owner).organization
      create(:membership, organization: organization, user: user)
      link = create(:coach_client, :active, organization: organization, coach: user)
      session = global_session
      week = global_composite("training_week", { 0 => session })
      copy = Blocks::DuplicateBlock.call(week, organization: organization, user: user)
      Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: week, performed_by: user,
                               starts_on: "2027-01-04").call
      plan = link.client.training_plans.sole

      service.call

      expect(Block.global).to contain_exactly(session, week)
      expect(Block.where(organization: organization).pluck(:created_by_id)).to eq([ nil, nil ])
      expect(copy.reload.slots.sole.child_block.copied_from_id).to eq(session.id)
      expect(plan.sessions.sole.source_block_id).to eq(session.id)

      described_class.new(user: link.client.reload, password: password).call
      expect(Session.count).to eq(0)
      expect(Block.global).to contain_exactly(session, week)
      expect(orphans).to be_empty
    end

    it "erases the copies of their name and email kept in other people's rows" do
      invitation = create(:invitation, :accepted, accepted_by: user, email: user.email)
      other_invitation = create(:invitation, :accepted)
      coach = create(:user, :coach)
      about_user = create(:notice, user: coach, payload: { client_id: user.id, client_name: "Luis" })
      about_other = create(:notice, user: coach, payload: { client_id: create(:user).id, client_name: "Ana" })

      service.call

      expect(Invitation.where(id: [ invitation.id, other_invitation.id ])).to contain_exactly(other_invitation)
      expect(Notice.where(id: [ about_user.id, about_other.id ])).to contain_exactly(about_other)
    end

    # NUTRI-039: the PDFs of their plan hold their name and their diet.
    it "deletes the exports of their plan with the stored files and the notices about them" do
      link = create(:coach_client, :active, client: user)
      create(:membership, organization: link.organization, user: link.coach, role: "coach")
      create(:session, training_plan: create(:training_plan, user: user, starts_on: Date.new(2026, 12, 14)))
      export = PlanExports::Create.call(link: link, requested_by: link.coach, from: "2026-12-14", to: "2026-12-27", include: "all")
      perform_enqueued_jobs(only: PlanExportJob)
      blob = export.reload.file.blob
      expect(blob.service.exist?(blob.key)).to be(true)
      expect(link.coach.notices.sole.payload).to include("client_name" => user.name)

      perform_enqueued_jobs { service.call }

      expect(PlanExport.count).to eq(0)
      expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
      expect(blob.service.exist?(blob.key)).to be(false)
      expect(link.coach.notices).to be_empty
    end

    it "keeps content other people authored (library items lose only the author)" do
      block = create(:block, created_by: user)
      service.call

      expect(block.reload.created_by_id).to be_nil
    end

    it "keeps the other members of the organization and the organization itself" do
      organization = create(:organization)
      create(:membership, organization: organization, user: user, role: "owner")
      other = create(:membership, organization: organization, role: "owner")

      service.call

      expect(Organization.exists?(organization.id)).to be(true)
      expect(Membership.exists?(other.id)).to be(true)
    end

    it "refuses a wrong password and deletes nothing" do
      described_class.new(user: user, password: "nope").tap do |bad|
        expect { bad.call }.to raise_error(DeleteAccount::Refused, I18n.t("users.errors.wrong_password"))
      end
      expect(User.exists?(user.id)).to be(true)
    end

    it "refuses a missing password" do
      expect { described_class.new(user: user, password: nil).call }.to raise_error(DeleteAccount::Refused)
    end

    it "refuses while the user is the last owner of an organization" do
      organization = create(:organization)
      create(:membership, organization: organization, user: user, role: "owner")
      create(:profile, user: user)

      expect { service.call }.to raise_error(DeleteAccount::Refused, I18n.t("users.errors.last_owner"))
      expect(User.exists?(user.id)).to be(true)
      expect(Profile.where(user_id: user.id)).to exist
    end
  end
end
