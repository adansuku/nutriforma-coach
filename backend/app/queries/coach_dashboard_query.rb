# frozen_string_literal: true

# The coach's home (NUTRI-050; rendered by the backoffice at /admin/panel,
# NUTRI-073).
# `links` is the organization's coach links already narrowed to the user's
# view_clients reach (CoachClientPolicy::Scope); `today` is the request's
# day (X-Time-Zone). Every list is one grouped query over the active
# clients, newest first, capped at LIMIT:
#   counts           → active and invited links
#   pending_checkins → check-ins dated today-6..today (no review state
#                      until NUTRI-061)
#   skipped_sessions → sessions dated today-7..today-1 the client did not
#                      complete (Completion), from all their plans
#   alerts           → CoachDashboard::AlertsQuery
class CoachDashboardQuery
  LIMIT = 20
  RECENT_DAYS = 7

  attr_reader :today

  def initialize(links:, today:)
    @links = links
    @today = today
  end

  # { client user id => CoachClient } of the active links in reach.
  def active_links
    @active_links ||= @links.active.includes(:client).index_by(&:client_id)
  end

  def counts
    by_status = @links.where(status: %w[active invited]).group(:status).count
    { active_clients: by_status.fetch("active", 0), invited_clients: by_status.fetch("invited", 0) }
  end

  def pending_checkins
    Checkin.where(user_id: active_links.keys, date: (today - (RECENT_DAYS - 1))..today)
           .order(date: :desc, created_at: :desc).limit(LIMIT).to_a
  end

  # Sessions carry `on_date` and `client_id` (the plan owner). Rest days are
  # never "skipped".
  def skipped_sessions
    Calendar::DatedItems.sessions_of(active_links.keys, today - RECENT_DAYS, today - 1)
                        .where.not(type: "rest")
                        .where.not(id: Completion.where(user_id: active_links.keys, kind: "session").select(:entity_id))
                        .select("training_plans.user_id AS client_id")
                        .reorder(Arel.sql("on_date DESC"), :position, :created_at).limit(LIMIT).to_a
  end

  def alerts
    CoachDashboard::AlertsQuery.new(links: @links, active_links: active_links, today: today).call
  end
end
