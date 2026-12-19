# frozen_string_literal: true

module PlanPdf
  # Who the plan is for and who wrote it (NUTRI-039): the client, the active
  # coach with their organization, the profile's sport and goal, and the next
  # dated goal. Every value may be nil but the client's name (their email only
  # when the account has no name).
  class Header
    def initialize(client)
      @client = client
      @profile = client.profile
    end

    def call
      link = @client.active_coach_link
      goal = dated_goal
      Content::Header.new(client: name_of(@client), coach: link && name_of(link.coach),
                          organization: link&.organization&.name, sport: @profile&.sport_name, goal: goal_label,
                          event: goal && event_label(goal), event_date: goal&.target_date)
    end

    private

    def name_of(user)
      user.name.presence || user.email
    end

    def goal_label
      @profile&.goal && I18n.t("backoffice.values.goal.#{@profile.goal}")
    end

    def dated_goal
      @profile&.goals&.where(status: "active", target_date: Time.zone.today..)&.order(:target_date)&.first
    end

    # Free text: the known events have a label.
    def event_label(goal)
      return I18n.t("plan_pdf.header.event") if goal.event_type.blank?

      I18n.t("backoffice.panel.common.values.goal_event").fetch(goal.event_type.to_sym) { Sport.name_for(goal.event_type) }
    end
  end
end
