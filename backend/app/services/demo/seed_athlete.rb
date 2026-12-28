# frozen_string_literal: true

module Demo
  # `bin/rails demo:seed` (NUTRI-030): the standalone athlete account for
  # showing the athlete app: eight weeks of use with the real engine and
  # services (plans, check-ins → adjustments, done sessions and meals, weigh-ins,
  # a dated goal, a substitution). Independent of the coach organization.
  # Idempotent: it removes and rebuilds only its own user (athlete@demo...).
  # Blocked in production; no email or push leaves the process.
  class SeedAthlete
    FEEDBACK_DONE = %w[done tough].map { |text| "sports.#{Accounts::ATHLETE_PROFILE[:sport]}.#{text}" }.freeze
    ENERGY = [ 3, 4, 3, 4, 4, 3, 4 ].freeze
    SLEEP = [ 4, 3, 3, 4, 3, 4, 4 ].freeze
    ADHERENCE = [ 4, 4, 3, 5, 4, 4, 5 ].freeze
    # Weeks with a few things missed; the later ones are clean, which is what
    # makes the streak.
    IMPERFECT_WEEKS = 5
    # Engine meals all have position 0: their order in the day is the schedule.
    MEAL_ORDER = Meal::DEFAULT_TIMES.sort_by(&:last).map(&:first).freeze
    OLD_NOTICE_AGE = 3.days

    # now: the moment the history ends at.
    def self.call(now: Time.current)
      new(now: now).call
    end

    def self.clear
      Guard.call!
      User.where(email: Accounts.athlete_email).find_each(&:destroy!)
    end

    def initialize(now: Time.current)
      @now = now
    end

    def call
      Guard.call!
      SportCatalog.sync!
      @clock = Clock.new
      @timeline = Timeline.new(@clock, weeks: Accounts::ATHLETE_WEEKS, now: @now)
      I18n.with_locale(Accounts::LOCALE) do
        Clock.without_jobs { rebuild }
      end
    ensure
      @clock&.reset
    end

    private

    def rebuild
      ActiveRecord::Base.transaction do
        self.class.clear
        create_user
        add_goal
        generate(1)
        full = Accounts::ATHLETE_WEEKS - 1
        (1..full).each do |number|
          weigh_in(number)
          live_week(number)
          check_in(number)
        end
        weigh_in(Accounts::ATHLETE_WEEKS)
        substitute
        live_week(Accounts::ATHLETE_WEEKS)
        read_old_notices
      end
      @user
    end

    def t(path)
      I18n.t("demo.#{path}", locale: Accounts::LOCALE)
    end

    def start_of(number)
      @timeline.week_start(number)
    end

    def create_user
      @timeline.at(start_of(1) - 1, 9)
      @user = User.create!(email: Accounts.athlete_email, password: Accounts::PASSWORD, role: "athlete",
                           name: t("athlete.name"))
      @user.create_profile!(Accounts::ATHLETE_PROFILE)
    end

    def add_goal
      @timeline.at(start_of(1) - 1, 11)
      goal = @user.profile.goals.create!(event_type: t("athlete.event_type"), status: "active",
                                         target_date: @timeline.today + (Accounts::ATHLETE_GOAL_IN_WEEKS * 7))
      AssignPhases.new(goal).call
    end

    # The job the check-in enqueues: runs in-process, at the moment the plan
    # would have been generated (the Monday of the week).
    def generate(number, checkin: nil)
      @timeline.at(start_of(number), 8)
      RegenerateWeeklyPlansJob.new.perform(@user.id, reason: "checkin", checkin_id: checkin&.id)
    end

    def weigh_in(number)
      @timeline.at(start_of(number), 7)
      @user.measurements.create!(date: start_of(number), weight: Accounts::ATHLETE_WEIGHTS.fetch(number - 1),
                                 body_fat_pct: (Accounts::ATHLETE_PROFILE[:body_fat_pct] - (number * 0.2)).round(1))
    end

    # Whatever the plan holds for that week is done on the day it is planned,
    # except a few things missed in the IMPERFECT_WEEKS.
    def live_week(number)
      @user.training_plans.find_by(starts_on: start_of(number))&.sessions&.each { |s| train(s, number) }
      @user.nutrition_plans.find_by(starts_on: start_of(number))&.meals&.each { |m| eat(m, number) }
    end

    def train(session, number)
      date = start_of(number) + session.day - 1
      return if session.type == "rest" || date >= @timeline.today

      @timeline.at(date, 19)
      if number <= IMPERFECT_WEEKS && (number + session.day) % 6 == 0
        SaveSessionFeedback.new(@user, session: session, status: "skipped", comment: t("sports.#{Accounts::ATHLETE_PROFILE[:sport]}.skipped")).call
      else
        complete(session)
        report(session, number) if number >= 3
      end
    end

    # Every exercise ticked, as in the app; a session without exercises is
    # marked itself.
    def complete(session)
      (session.session_exercises.to_a + [ session ]).each do |record|
        ToggleCompletion.new(@user, record: record, completed: true).call
      end
    end

    def report(session, number)
      SaveSessionFeedback.new(@user, session: session, status: "done", rpe: 6 + ((number + session.day) % 3),
                                     comment: (t(FEEDBACK_DONE[session.day % 2]) if (number + session.day).even?)).call
    end

    # Eaten at its scheduled time, so today only has the meals already due.
    def eat(meal, number)
      date = start_of(number) + meal.day - 1
      eaten_at = Time.zone.parse("#{date} #{Meal::DEFAULT_TIMES.fetch(meal.type)}")
      return if eaten_at > @timeline.now
      return if number <= IMPERFECT_WEEKS && (meal.day + MEAL_ORDER.index(meal.type)) % 5 == 0

      @timeline.at(eaten_at)
      ToggleCompletion.new(@user, record: meal, completed: true).call
    end

    def check_in(number)
      date = start_of(number) + 6
      @timeline.at(date, 19)
      plan = @user.training_plans.find_by(starts_on: start_of(number))
      cycle = number - 1
      params = { week: number, date: date, weight: Accounts::ATHLETE_WEIGHTS.fetch(number - 1), hunger: 3,
                 energy: ENERGY[cycle], sleep: SLEEP[cycle], adherence: ADHERENCE[cycle],
                 workouts_done: Completion.workout_days(plan), rpe: 6 + (cycle % 3), performance: 3 + (number % 2) }
      checkin, = ProcessCheckin.new(@user, params).call
      generate(number + 1, checkin: checkin)
    end

    # One swapped meal, on the Monday the plan arrives: Sunday's dinner, for
    # another dinner. Overwrites the plan row and records the event.
    def substitute
      @timeline.at(start_of(Accounts::ATHLETE_WEEKS), 10)
      meal = @user.nutrition_plans.find_by!(starts_on: start_of(Accounts::ATHLETE_WEEKS))
                  .meals.find_by!(day: 7, type: "dinner")
      replacement = Recipe.global.published.where("'dinner' = ANY(tags)").where.not(id: meal.recipe_id).order(:name).first
      return unless replacement

      ApplySubstitution.new(@user, kind: "meal", record: meal, new_id: replacement.id, reason: "disliked").call
    end

    # Only the recent notices stay unread, as for someone who uses the app.
    def read_old_notices
      stamp = @timeline.now - 1.day
      @user.notices.unread.where(created_at: ...(@timeline.now - OLD_NOTICE_AGE))
           .update_all(read_at: stamp, updated_at: stamp)
    end
  end
end
