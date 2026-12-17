# frozen_string_literal: true

# The coach's home (NUTRI-050, docs/03-api → GET /organizations/:id/dashboard)
# from a CoachDashboardQuery. Every item names its coach link
# (`coach_client_id`, the {id} of /organizations/:org/clients/:id) and the
# client's display name. Dates are ISO "YYYY-MM-DD".
class CoachDashboardSerializer
  def self.call(organization, query)
    links = query.active_links
    {
      organization_id: organization.id,
      counts: query.counts,
      pending_checkins: query.pending_checkins.map { |checkin| checkin(links.fetch(checkin.user_id), checkin) },
      skipped_sessions: query.skipped_sessions.map { |s| session(links.fetch(s.read_attribute("client_id")), s) },
      alerts: query.alerts.map { |alert| alert(alert) }
    }
  end

  def self.checkin(link, checkin)
    item(link).merge(checkin_id: checkin.id, date: checkin.date.iso8601, week: checkin.week,
                     adherence: checkin.adherence, energy: checkin.energy)
  end

  def self.session(link, session)
    item(link).merge(session_id: session.id, date: session.read_attribute("on_date").iso8601,
                     name: session.name, type: session.type)
  end

  def self.alert(alert)
    { kind: alert[:kind] }.merge(item(alert[:link])).merge(date: alert[:date].iso8601, detail: alert[:detail])
  end

  def self.item(link)
    { coach_client_id: link.id, client_name: CoachClientSerializer.client_name(link) }
  end
  private_class_method :checkin, :session, :alert, :item
end
