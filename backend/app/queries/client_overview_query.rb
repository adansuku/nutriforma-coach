# frozen_string_literal: true

# A client's file for the coach (NUTRI-050; rendered by the backoffice at
# /admin/panel/clients/:id, NUTRI-073). Only an active link shows
# the client's data: an invitation has no client yet, and an unlinked
# (archived) client's data is theirs again — both get no profile, empty
# collections, empty progress series and no plans.
#   goals    → active goals, by target date
#   checkins → the last CHECKINS, newest first (as GET /checkins)
#   progress → ProgressQuery over the last PROGRESS_WEEKS weeks
#   sessions → those of the last RECENT_DAYS up to today that are done,
#              skipped or commented, newest first (NUTRI-054)
#   plans    → the plan covering today, else the most recent (current_first)
class ClientOverviewQuery
  CHECKINS = 8
  PROGRESS_WEEKS = 12
  EMPTY_PROGRESS = { weight: [], adherence: [], performance: [], energy: [] }.freeze

  RECENT_DAYS = 14

  # state: :done, :skipped or :pending (commented, then unmarked).
  RecentSession = Data.define(:record, :date, :state, :rpe, :comment)

  attr_reader :profile

  def initialize(link, today:)
    @today = today
    @client = link.active? ? link.client : nil
    @profile = @client&.profile
  end

  def goals
    return [] unless profile

    profile.goals.where(status: "active").order(:target_date, :created_at).to_a
  end

  def injuries
    profile ? profile.injuries.order(:created_at).to_a : []
  end

  def checkins
    return [] unless @client

    @client.checkins.order(week: :desc, created_at: :desc).limit(CHECKINS).to_a
  end

  def progress
    return EMPTY_PROGRESS unless @client

    ProgressQuery.new(@client).call(from: @today - PROGRESS_WEEKS.weeks, to: @today, compliance: false)
  end

  def recent_sessions
    return [] unless @client

    sessions = Calendar::DatedItems.sessions_between(@client, @today - (RECENT_DAYS - 1), @today).to_a
    ids = sessions.map(&:id)
    done = @client.completions.where(kind: "session", entity_id: ids).pluck(:entity_id).to_set
    feedbacks = SessionFeedback.by_session(@client.id, ids)
    sessions.filter_map { |session| recent_session(session, done.include?(session.id), feedbacks[session.id]) }
            .sort_by.with_index { |entry, index| [ -entry.date.jd, index ] }
  end

  def training_plan
    @client&.training_plans&.current_first(@today)&.first
  end

  def nutrition_plan
    @client&.nutrition_plans&.current_first(@today)&.first
  end

  private

  def recent_session(session, done, feedback)
    skipped = !done && feedback&.skipped
    return unless done || skipped || feedback&.comment

    state = done ? :done : (skipped ? :skipped : :pending)
    RecentSession.new(record: session, date: session.read_attribute("on_date"), state: state,
                      rpe: (feedback&.rpe if done), comment: feedback&.comment)
  end
end
