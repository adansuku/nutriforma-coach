# frozen_string_literal: true

module Demo
  # Fixed identities of the demo coach organization (NUTRI-065). Every demo
  # row hangs from one of these emails, which is how a re-run finds and
  # rebuilds only its own data.
  module Accounts
    DOMAIN = "demo.nutriforma.dev"
    PASSWORD = "demopass123"
    LOCALE = :es

    TEAM = { owner: "owner", coach: "coach", assistant: "assistant" }.freeze

    # One entry per client: the profile and how the coach plans for them.
    #   coach:    team member the client is linked to;
    #   template: catalog_key of the Nutriforma week of their sport the coach
    #             repeats for PLAN_WEEKS (NUTRI-115; db/catalog/templates),
    #             of the client's level and days per week;
    #   weights:  weekly weigh-ins, oldest first (a believable trend);
    #   goal:     a dated goal this many weeks ahead (none without it);
    #   pending_checkin: a check-in of this week waits for the coach's review;
    #   quiet_days: nothing done in the last N days (client gone quiet);
    #   injury: an injury area reported two days ago;
    #   discomfort_week: that week's check-in reports a discomfort.
    CLIENTS = [
      { key: :gym, sport: "gym", coach: :coach, assistant: true, template: "strength-upper-lower-4-days",
        profile: { age: 31, sex: "female", weight: 58.2, height: 165.0, body_fat_pct: 23.0, goal: "strength",
                   level: "intermediate", days_per_week: 4, session_minutes: 70, equipment: "gym" },
        weights: [ 58.2, 58.3, 58.5, 58.6, 58.8, 59.0 ] },
      { key: :gym_fat_loss, sport: "gym", coach: :owner, assistant: false, template: "strength-full-body-3-days",
        profile: { age: 43, sex: "male", weight: 91.4, height: 178.0, body_fat_pct: 28.0, goal: "lose_fat",
                   level: "beginner", days_per_week: 3, session_minutes: 60, equipment: "gym" },
        weights: [ 91.4, 90.9, 90.5, 89.9, 89.6, 89.1 ], pending_checkin: true },
      { key: :padel, sport: "padel", coach: :coach, assistant: true, template: "padel-in-season-week",
        profile: { age: 38, sex: "female", weight: 66.0, height: 170.0, body_fat_pct: 27.0, goal: "health",
                   level: "intermediate", days_per_week: 4, session_minutes: 60, equipment: "gym" },
        weights: [ 66.0, 65.8, 65.9, 65.5, 65.3, 65.2 ], pending_checkin: true },
      { key: :padel_match, sport: "padel", coach: :owner, assistant: false, template: "padel-preseason-week",
        profile: { age: 29, sex: "male", weight: 78.6, height: 181.0, body_fat_pct: 16.0, goal: "performance",
                   level: "advanced", days_per_week: 5, session_minutes: 75, equipment: "gym" },
        weights: [ 78.6, 78.5, 78.3, 78.2, 78.2, 78.0 ], goal: { event_type: "competition", weeks: 9 },
        injury: "codo", discomfort_week: 4 },
      { key: :boxing, sport: "boxing", coach: :coach, assistant: true, template: "boxing-advanced-week",
        profile: { age: 27, sex: "male", weight: 75.8, height: 177.0, body_fat_pct: 14.0, goal: "performance",
                   level: "advanced", days_per_week: 5, session_minutes: 60, equipment: "gym" },
        weights: [ 75.8, 75.7, 75.5, 75.4, 75.3, 75.2 ], pending_checkin: true },
      { key: :hyrox, sport: "hyrox", coach: :coach, assistant: false, template: "hyrox-build-week",
        profile: { age: 33, sex: "male", weight: 84.0, height: 183.0, body_fat_pct: 13.0, goal: "performance",
                   level: "advanced", days_per_week: 5, session_minutes: 75, equipment: "gym" },
        weights: [ 84.0, 83.9, 83.8, 83.6, 83.6, 83.5 ], goal: { event_type: "competition", weeks: 7 }, quiet_days: 8 },
      { key: :trail, sport: "trail", coach: :coach, assistant: true, template: "trail-base-week",
        profile: { age: 34, sex: "female", weight: 64.8, height: 168.0, body_fat_pct: 24.0, goal: "performance",
                   level: "intermediate", days_per_week: 5, session_minutes: 60, equipment: "gym" },
        weights: [ 64.8, 64.6, 64.3, 64.0, 63.9, 63.6 ], goal: { event_type: "half_marathon", weeks: 14 },
        discomfort_week: 3 }
    ].freeze

    # Length of the plan laid on each client's calendar.
    PLAN_WEEKS = 8

    # Clients of earlier versions of the demo: demo:seed leaves their accounts
    # alone, only the explicit demo:clear removes them (NUTRI-115).
    RETIRED_CLIENTS = %i[running strength].freeze

    PENDING_INVITATION = "invited.client"

    # The standalone athlete (NUTRI-030): no organization, no coach; the app
    # as an individual user sees it after eight weeks of use.
    ATHLETE = "athlete"
    ATHLETE_WEEKS = 8
    ATHLETE_PROFILE = { age: 36, sex: "male", weight: 79.6, height: 178.0, body_fat_pct: 20.0, goal: "lose_fat",
                        level: "intermediate", days_per_week: 4, session_minutes: 60, equipment: "gym",
                        sport: "road", diet_prefs: [], allergies: [] }.freeze
    # Weekly weigh-ins, oldest first: a believable slow loss.
    ATHLETE_WEIGHTS = [ 79.6, 79.3, 79.1, 78.6, 78.5, 78.0, 77.8, 77.4 ].freeze
    ATHLETE_GOAL_IN_WEEKS = 8

    module_function

    def email(local_part)
      "#{local_part}@#{DOMAIN}"
    end

    def team_email(role)
      email(TEAM.fetch(role))
    end

    def client_email(key)
      email("client.#{key}")
    end

    def pending_invitation_email
      email(PENDING_INVITATION)
    end

    def athlete_email
      email(ATHLETE)
    end

    def team_emails
      TEAM.keys.map { |role| team_email(role) }
    end

    # The invited client has no account after the seed, but signing up with
    # that email and accepting the invitation is part of the demo.
    def client_emails
      CLIENTS.map { |c| client_email(c[:key]) } + [ pending_invitation_email ]
    end

    def retired_client_emails
      RETIRED_CLIENTS.map { |key| client_email(key) }
    end

    # Every email demo:seed rebuilds; no other user is ever deleted but the
    # standalone athlete and, with demo:clear, the retired clients.
    def all_emails
      team_emails + client_emails
    end

    # The accounts that can sign in right after the seed.
    def seeded_emails
      all_emails - [ pending_invitation_email ]
    end

    def organization_name
      I18n.t("demo.organization_name", locale: LOCALE)
    end
  end
end
