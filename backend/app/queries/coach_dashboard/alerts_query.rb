# frozen_string_literal: true

module CoachDashboard
  # Alerts of the coach's home (NUTRI-050). PROVISIONAL defaults, pending
  # validation with real coaches (vision §Panel del entrenador):
  #   no_checkin         → active client accepted >= 14 days ago without a
  #                        check-in dated in the last 14 days (today-13..today);
  #                        date = last check-in, else the acceptance day
  #   injury             → injury of an active client created in the last
  #                        7 days (today-6..today); detail = its area key
  #   invitation_expired → invited link past expires_at; detail = its email
  # Returns [{ kind:, link:, date:, detail: }], newest first, max LIMIT.
  class AlertsQuery
    KINDS = %w[no_checkin injury invitation_expired].freeze
    NO_CHECKIN_DAYS = 14
    INJURY_DAYS = 7
    LIMIT = CoachDashboardQuery::LIMIT

    def initialize(links:, active_links:, today:)
      @links = links
      @active_links = active_links
      @today = today
    end

    def call
      (no_checkin + injuries + expired_invitations)
        .sort_by { |alert| [ -alert[:date].jd, KINDS.index(alert[:kind]), alert[:link].id ] }
        .first(LIMIT)
    end

    private

    def no_checkin
      last_checkins = Checkin.where(user_id: @active_links.keys, date: ..@today).group(:user_id).maximum(:date)
      cutoff = @today - NO_CHECKIN_DAYS
      @active_links.values.filter_map do |link|
        accepted_on = link.accepted_at && local_date(link.accepted_at)
        next if accepted_on.nil? || accepted_on > cutoff

        last_on = last_checkins[link.client_id]
        alert("no_checkin", link, last_on || accepted_on) if last_on.nil? || last_on <= cutoff
      end
    end

    def injuries
      Injury.joins(:profile).where(profiles: { user_id: @active_links.keys })
            .where(created_at: (@today - (INJURY_DAYS - 1)).beginning_of_day..)
            .select("injuries.*, profiles.user_id AS client_id")
            .order(created_at: :desc).limit(LIMIT)
            .map do |injury|
              alert("injury", @active_links[injury.read_attribute("client_id")], local_date(injury.created_at), injury.area)
            end
    end

    def expired_invitations
      @links.invited.where(expires_at: ..Time.current).order(expires_at: :desc).limit(LIMIT)
            .map { |link| alert("invitation_expired", link, local_date(link.expires_at), link.email) }
    end

    def alert(kind, link, date, detail = nil)
      { kind: kind, link: link, date: date, detail: detail }
    end

    # The day of a timestamp in the request's zone.
    def local_date(time)
      time.in_time_zone.to_date
    end
  end
end
