# frozen_string_literal: true

class Notify
  # A notice to the active coach of `client` (NUTRI-059), with the client's
  # name in the payload. Nothing when the client has no active coach link.
  class ToCoach
    def self.call(client:, kind:, payload: {}, dedupe_key: nil)
      link = client.active_coach_link
      return unless link

      Notify.call(user: link.coach, kind: kind, dedupe_key: dedupe_key,
                  payload: payload.merge(client_id: client.id, client_name: client.name.presence || client.email,
                                    coach_client_id: link.id))
    end
  end
end
