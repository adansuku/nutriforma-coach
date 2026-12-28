# frozen_string_literal: true

# Serializer for an in-app notice (docs/03-api → /notices).
class NoticeSerializer
  def self.call(notice)
    { id: notice.id, kind: notice.kind, payload: notice.payload, read_at: notice.read_at,
      created_at: notice.created_at }
  end
end
