# frozen_string_literal: true

module Demo
  # One demo client from signing up to today: account, profile, link to the
  # coach, plans, five weeks of lived history and the current week. Every
  # write goes through the same services the app uses, with the clock set to
  # the day it would have happened (see Timeline).
  class SimulateClient
    FULL_WEEKS = Timeline::WEEKS - 1
    CURRENT_WEEK = Timeline::WEEKS
    # Weekly check-in answers, cycled per client and week (1-5 scales).
    ENERGY = [ 3, 4, 3, 4, 4, 3 ].freeze
    SLEEP = [ 4, 3, 3, 4, 3, 4 ].freeze
    ADHERENCE = [ 4, 4, 3, 5, 4, 4 ].freeze
    DECISIONS = %w[apply modify discard apply apply].freeze
    NOTE_KEYS = { "apply" => "applied", "modify" => "modified", "discard" => "discarded" }.freeze

    Result = Data.define(:user, :link)

    def initialize(timeline:, team:, library:, definition:, index:)
      @timeline = timeline
      @team = team
      @library = library
      @definition = definition
      @index = index
    end

    def call
      @user = create_user
      @link = connect
      add_goal
      start_plans
      (1..FULL_WEEKS).each do |number|
        weigh_in(number)
        live_week(number)
        next if start_of(number) + 6 > last_active_day && @definition[:quiet_days]

        submit_checkin(number)
        decide(number)
      end
      weigh_in(CURRENT_WEEK)
      live_week(CURRENT_WEEK)
      add_injury
      submit_pending_checkin if @definition[:pending_checkin]
      Result.new(user: @user, link: @link.reload)
    end

    private

    def key
      @definition[:key]
    end

    def coach
      @team.member(@definition[:coach])
    end

    def engine?
      @definition[:engine]
    end

    def start_of(number)
      @timeline.week_start(number)
    end

    def t(path)
      I18n.t("demo.#{path}", locale: Accounts::LOCALE)
    end

    def create_user
      @timeline.at(start_of(1) - 1, 9)
      user = User.create!(email: Accounts.client_email(key), password: Accounts::PASSWORD, role: "athlete",
                          name: t("clients.#{key}.name"))
      user.create_profile!(@definition[:profile].merge(sport: @definition[:sport], diet_prefs: [], allergies: []))
      user
    end

    # Invitation and acceptance, then the coach's setup of the link.
    def connect
      invitation = InviteClient.new(organization: @team.organization, invited_by: coach, email: @user.email,
                                    coach_id: coach.id).call
      @timeline.at(start_of(1) - 1, 10)
      link = AcceptClientInvitation.new(user: @user, coach_client: invitation).call
      manager = ManageCoachClient.new(link)
      manager.update!(engine_plans: true) if engine?
      manager.add_assistant!(@team.assistant.id) if @definition[:assistant]
      link
    end

    def add_goal
      weeks = @definition[:goal_in_weeks]
      return unless weeks

      @timeline.at(start_of(1) - 1, 11)
      goal = @user.profile.goals.create!(event_type: t("clients.#{key}.event_type"),
                                         target_date: @timeline.today + (weeks * 7), status: "active")
      AssignPhases.new(goal).call
    end

    # --- Plans ----------------------------------------------------------

    def start_plans
      @timeline.at(start_of(1), 8)
      if engine?
        RegenerateWeeklyPlansJob.new.perform(@user.id)
      else
        apply(@library.programs.fetch(@definition[:sport]), until_on: nil)
        apply(@library.nutrition_week, until_on: start_of(1) + (BuildLibrary::PROGRAM_WEEKS * 7) - 1)
      end
    end

    def apply(block, until_on:)
      Calendar::ApplyBlock.new(organization: @team.organization, coach_client: @link, block: block, performed_by: coach,
                               starts_on: start_of(1), until_on: until_on).call
    end

    # --- Lived weeks ----------------------------------------------------

    def weigh_in(number)
      @timeline.at(start_of(number), 7)
      @user.measurements.create!(date: start_of(number), weight: @definition[:weights].fetch(number - 1),
                                 body_fat_pct: (@definition[:profile][:body_fat_pct] - (number * 0.15)).round(1))
    end

    # A client "gone quiet" (quiet_days) has nothing done in its last days.
    def last_active_day
      @timeline.today - 1 - @definition.fetch(:quiet_days, 0)
    end

    def live_week(number)
      plan = @user.training_plans.find_by(starts_on: start_of(number))
      plan&.sessions&.each { |session| train(session, number) }
      return if number < FULL_WEEKS - 1

      @user.nutrition_plans.find_by(starts_on: start_of(number))&.meals&.each_with_index do |meal, position|
        eat(meal, number, position)
      end
    end

    def train(session, number)
      date = start_of(number) + session.day - 1
      return if session.type == "rest" || date > last_active_day

      @timeline.at(date, 19)
      if (number + @index + session.day) % 7 == 0 && number >= 3
        SaveSessionFeedback.new(@user, session: session, status: "skipped", comment: t("feedback.skipped")).call
      elsif number >= 4
        SaveSessionFeedback.new(@user, session: session, status: "done", rpe: 6 + ((number + session.day) % 3),
                                       comment: feedback_comment(session, number)).call
      else
        ToggleCompletion.new(@user, record: session, completed: true).call
      end
    end

    def feedback_comment(session, number)
      return unless (number + session.day).even?

      t((session.day % 3).zero? ? "feedback.tough" : "feedback.done")
    end

    def eat(meal, number, position)
      date = start_of(number) + meal.day - 1
      return if date > last_active_day || (meal.day + position + @index) % 5 == 0

      @timeline.at(date, 21)
      ToggleCompletion.new(@user, record: meal, completed: true).call
    end

    # --- Check-ins ------------------------------------------------------

    def checkin_params(number, date)
      plan = @user.training_plans.find_by(starts_on: start_of(number))
      cycle = (number + @index) % 6
      { week: number, date: date, weight: @definition[:weights].fetch(number - 1), hunger: 3,
        energy: ENERGY[cycle], sleep: SLEEP[cycle], adherence: ADHERENCE[cycle],
        workouts_done: Completion.workout_days(plan), rpe: 6 + (cycle % 3), performance: 3 + (number % 2),
        discomfort: (t("checkin.discomfort") if key == :trail && number == 3) }
    end

    def submit_checkin(number)
      date = start_of(number) + 6
      @timeline.at(date, 19)
      @checkin, _adjustment, @review = ProcessCheckin.new(@user, checkin_params(number, date)).call
    end

    # The coach reviews it on Monday morning; for the engine clients the next
    # week is then generated, as the regeneration job does after a decision.
    def decide(number)
      @timeline.at(start_of(number + 1), 9)
      action = DECISIONS[(number - 1 + @index) % DECISIONS.size]
      result = Checkins::DecideReview.new(review: @review, action: action, decided_by: coach, today: @timeline.today,
                                          kcal_pct: -5, volume_pct: -10, comment: review_comment(action, number)).call
      return unless result.effect == :regeneration

      RegenerateWeeklyPlansJob.new.perform(@user.id, reason: "checkin", checkin_id: @checkin.id)
    end

    def review_comment(action, number)
      t("notes.#{NOTE_KEYS.fetch(action)}") if (number + @index).even?
    end

    # Left for the coach to decide: a check-in of the current week.
    def submit_pending_checkin
      @timeline.at(@timeline.now - (2 + @index).hours)
      ProcessCheckin.new(@user, checkin_params(CURRENT_WEEK, @timeline.today)).call
    end

    def add_injury
      return unless @definition[:injury]

      @timeline.at(@timeline.today - 2, 10)
      @user.profile.injuries.create!(area: @definition[:injury])
    end
  end
end
