# frozen_string_literal: true

# The clients list of the coach panel (NUTRI-073, /admin/panel/clients).
# `links` is the organization's coach links already narrowed to the user's
# view_clients reach (CoachClientPolicy::Scope). Filters by status and by a
# case-insensitive search over the client's name and email and the
# invitation email. Newest first, no pagination (provisional).
class CoachClientsQuery
  def initialize(links)
    @links = links
  end

  def call(statuses:, search: nil)
    scope = @links.where(status: statuses).includes(:coach, :client).order(created_at: :desc)
    term = search.to_s.strip
    return scope if term.empty?

    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
    matching_users = User.where("users.name ILIKE :pattern OR users.email ILIKE :pattern", pattern: pattern).select(:id)
    scope.where(client_id: matching_users).or(scope.where("coach_clients.email ILIKE ?", pattern))
  end
end
