# frozen_string_literal: true

module Demo
  # What fills the coach's Mensajes and Avisos on top of what the lived weeks
  # already produced (check-in, session and invitation notices): the
  # conversations, a few alerts and the read state, plus one invitation still
  # waiting for the client.
  class AddActivity
    # Conversations the coach side has already read; the others stay unread.
    READ_BY_COACH = %i[gym_fat_loss boxing trail].freeze
    OLD_NOTICE_AGE = 3.days

    def initialize(timeline:, team:, clients:)
      @timeline = timeline
      @team = team
      @clients = clients
    end

    def call
      @clients.each_with_index { |(definition, client), index| converse(definition, client, index) }
      add_alerts
      read_old_notices
      invite_new_client
    end

    private

    def t(path, **)
      I18n.t("demo.#{path}", locale: Accounts::LOCALE, **)
    end

    def sender(line, client)
      case line[:from].to_sym
      when :client then client.user
      when :assistant then @team.assistant
      else client.link.coach
      end
    end

    def converse(definition, client, index)
      key = definition[:key]
      lines = t("messages.#{key}")
      conversation = Conversation.for_link(client.link)
      lines.each_with_index do |line, position|
        @timeline.at(@timeline.now - ((index + 1) * 3).hours + (position * 20).minutes)
        Messages::Send.new(conversation: conversation, sender: sender(line, client), body: line[:body]).call
      end
      return unless READ_BY_COACH.include?(key)

      @timeline.at(@timeline.now - 1.minute)
      Messages::MarkRead.new(conversation: conversation, user: client.link.coach).call
    end

    # Notices the services don't raise on their own in the seed: a reported
    # injury and a client who went quiet.
    def add_alerts
      @timeline.at(@timeline.now - 5.hours)
      @clients.each do |definition, client|
        notify_injury(definition, client) if definition[:injury]
        notify_inactive(client) if definition[:quiet_days]
      end
    end

    def payload(client)
      { coach_client_id: client.link.id, client_id: client.user.id, client_name: client.user.name }
    end

    def notify_injury(definition, client)
      injury = client.user.profile.injuries.find_by!(area: definition[:injury])
      Notify.call(user: client.link.coach, kind: "injury_reported", dedupe_key: "injury_reported:#{injury.id}",
                  payload: payload(client).merge(injury_id: injury.id, area: injury.area))
    end

    # Same key as ClientInactivityJob (the day of the last activity), so the
    # daily job does not raise a second notice for the same episode.
    def notify_inactive(client)
      last_on = [ client.user.completions, client.user.session_feedbacks, client.user.checkins ]
                .filter_map { |rows| rows.maximum(:created_at) }.max.to_date
      Notify.call(user: client.link.coach, kind: "client_inactive",
                  dedupe_key: "client_inactive:#{client.user.id}:#{last_on}",
                  payload: payload(client).merge(days: (@timeline.today - last_on).to_i))
    end

    # Older notices read, recent ones unread: the list shows both states.
    def read_old_notices
      stamp = @timeline.now - 1.day
      Notice.where(user_id: [ @team.owner.id, @team.coach.id ], read_at: nil)
            .where(created_at: ...(@timeline.now - OLD_NOTICE_AGE))
            .update_all(read_at: stamp, updated_at: stamp)
    end

    def invite_new_client
      @timeline.at(@timeline.now - 1.day)
      InviteClient.new(organization: @team.organization, invited_by: @team.owner,
                       email: Accounts.pending_invitation_email).call
    end
  end
end
