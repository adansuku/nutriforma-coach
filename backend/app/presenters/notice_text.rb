# frozen_string_literal: true

# Title and body of a notice for emails and the coach panel (NUTRI-059). The
# athlete app owns the texts of the athlete's list; the backend only renders
# them where it sends them itself. Texts: `notifications.kinds.<kind>`.
class NoticeText
  # Variables every text may use; a payload without one reads blank.
  VARIABLES = {
    client: "client_name", coach: "coach_name", week: "week", session: "session_name", area: "area",
    days: "days", comment: "comment", count: "count"
  }.freeze

  def initialize(kind, payload)
    @kind = kind.to_s
    @payload = (payload || {}).stringify_keys
  end

  def title
    translate(:title)
  end

  def body
    translate(:body)
  end

  private

  def translate(part)
    I18n.t("notifications.kinds.#{@kind}.#{part}", **values)
  end

  def values
    VARIABLES.transform_values { |key| @payload[key].to_s }
  end
end
