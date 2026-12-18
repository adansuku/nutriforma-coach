# frozen_string_literal: true

module Ai
  module Prompts
    # The rule lines of a block prompt (NUTRI-056), per kind. Limits mirror
    # Validators::BlockPlan / BlockRows / BlockNewItems (PROVISIONAL).
    class BlockRules
      GOALS = {
        "training_session" => "one training session",
        "training_week" => "one training week",
        "training_program" => "a multi-week training program",
        "nutrition_day" => "one day of meals",
        "nutrition_week" => "one week of meals"
      }.freeze

      def initialize(context)
        @context = context
        @brief = context.brief
      end

      def lines
        [ *common, *(@brief.training_block? ? training : nutrition), *structure ]
      end

      private

      def common
        [ 'Reference a library item by its exact id in "item"; never invent ids.',
          "Only when nothing in the list fits, add at most 5 new items in \"#{new_key}\", each with a short unique " \
          '"ref" (for example "new-1"), and use that ref as "item". New items must respect every rule of the brief.',
          'Every "ref" of sessions, days, weeks and new items is unique; slots and "program" use those refs.',
          '"name" (at most 120 characters) and "description" are in Spanish; leave the lists that do not apply empty.' ]
      end

      def new_key
        @brief.training_block? ? "new_exercises" : "new_recipes"
      end

      def training
        sets = @context.sets_range
        [ "Prescription: sets 1-10, rest_seconds 0-600, duration_seconds up to 14400, distance_m up to 100000; " \
          "use null for what does not apply.",
          ("Never exceed the level: #{sets.first}-#{sets.last} sets per exercise." if sets),
          ("Fit each session in about #{@brief.session_minutes} minutes." if @brief.session_minutes),
          ("Never use exercises that load the injured areas (muscle groups: #{@context.excluded_groups.join(", ")})." if @context.excluded_groups.any?),
          ("\"session_type\" is one of #{@context.session_types.join(", ")}, or null." if @context.session_types.any?),
          "1 to 12 exercises per session, at most 12 sessions in total." ].compact
      end

      def nutrition
        [ 'Each meal row has "servings" between 0.25 and 10, a "meal_type" and a "time" (HH:MM) or null.',
          ("The backend scales the servings to #{@brief.kcal} kcal per day: choose servings for the proportion between meals only." if @brief.kcal),
          ("Plan #{@brief.meals_per_day} meals per day." if @brief.meals_per_day),
          "Every diet and excluded allergen of the brief holds for every recipe.",
          "1 to 12 meal rows per day, at most 7 days in total." ].compact
      end

      def structure
        case @brief.kind
        when "training_session" then [ 'Exactly one session in "sessions"; "days", "weeks" and "program" stay empty.' ]
        when "training_week" then [ week_line ]
        when "training_program" then program_lines
        when "nutrition_day" then [ 'Exactly one day in "days"; "sessions", "weeks" and "program" stay empty.' ]
        else [ 'One week in "weeks" with 7 slots (day_offset 0-6, one day each) pointing at 2 to 7 distinct days; "program" stays empty.' ]
        end
      end

      def week_line
        "One week in \"weeks\" with #{@brief.days_per_week} sessions on different days (day_offset 0-6, 0 is the " \
          'first day of the week); "program" stays empty.'
      end

      def program_lines
        [ "\"program\" lists exactly #{@brief.weeks} week refs in order; a week may repeat; at most 6 distinct weeks.",
          "Every week has #{@brief.days_per_week} sessions on different days (day_offset 0-6).",
          "Progressive overload: the weekly volume (sets + minutes) rises at most " \
          "#{(@context.volume_increase_max * 100).round} % from one week to the next, and every " \
          "#{@context.deload_every_weeks}th week is a lighter one." ]
      end
    end
  end
end
