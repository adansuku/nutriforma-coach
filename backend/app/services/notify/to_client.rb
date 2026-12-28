# frozen_string_literal: true

class Notify
  # A notice to the client of an active coach link about what their coach did
  # (NUTRI-059), with the coach's name in the payload.
  class ToClient
    def self.call(link:, kind:, payload: {}, dedupe_key: nil)
      return unless link.client

      coach = link.coach
      Notify.call(user: link.client, kind: kind, dedupe_key: dedupe_key,
                  payload: payload.merge(coach_id: coach.id, coach_name: coach.name.presence || coach.email))
    end
  end
end
