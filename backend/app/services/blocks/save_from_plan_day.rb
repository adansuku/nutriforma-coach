# frozen_string_literal: true

module Blocks
  # Saves a day of a client's nutrition plan as a nutrition_day block of the
  # organization (NUTRI-047). The caller finds the plan through
  # Blocks::NutritionPlansInReachQuery (out of reach → 404) and authorizes
  # the creation before. The block gets:
  #   - name, description, tags, status from `attributes`;
  #   - sport: `attributes[:sport]`, else the client's profile sport;
  #   - one recipe row per meal of `day` (1..7), ordered by the client's
  #     meal time, with its recipe, servings (nil → 1), meal_type = the
  #     meal's type and time = the client's resolved time for that type;
  #   - allow_substitutions from `attributes`, else true only when every
  #     meal of the day allows it;
  #   - source "plan".
  # A day outside 1..7 (`base` plan_day_outside_week) or without meals
  # (`recipes` empty_plan_day) is ActiveRecord::RecordInvalid (→ 422). Goes
  # through Blocks::SaveBlock.create, so its rules and errors apply (a
  # recipe no longer in the organization's library → 422).
  class SaveFromPlanDay
    ATTRIBUTES = %i[name description tags status sport allow_substitutions].freeze
    DAYS = (1..7)

    def self.call(organization:, user:, plan:, day:, attributes:)
      new(organization: organization, user: user, plan: plan, day: day, attributes: attributes).call
    end

    def initialize(organization:, user:, plan:, day:, attributes:)
      @organization = organization
      @user = user
      @plan = plan
      @day = Integer(day.to_s, 10, exception: false)
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
    end

    def call
      fail_with(:base, :plan_day_outside_week) unless DAYS.cover?(@day)
      fail_with(:recipes, :empty_plan_day) if meals.empty?

      SaveBlock.create(organization: @organization, user: @user,
                       attributes: { allow_substitutions: meals.all?(&:allow_substitutions) }
                                     .merge(@attributes, kind: "nutrition_day",
                                                         sport: @attributes[:sport].presence || profile&.sport),
                       recipes: recipe_rows, source: "plan")
    end

    private

    def meals
      @meals ||= @plan.meals.where(day: @day).to_a
    end

    def recipe_rows
      meals.sort_by { |meal| [ meal_time(meal).to_s, Meal::TYPES.index(meal.type) || Meal::TYPES.size,
                                meal.created_at, meal.id ] }
           .map do |meal|
        { recipe_id: meal.recipe_id, servings: meal.servings || 1.0, meal_type: meal.type, time: meal_time(meal) }
      end
    end

    def meal_time(meal)
      times[meal.type]
    end

    def times
      @times ||= profile&.resolved_meal_times || Meal::DEFAULT_TIMES
    end

    def profile
      @plan.user.profile
    end

    def fail_with(attribute, error)
      block = Block.new(organization: @organization, kind: "nutrition_day")
      block.errors.add(attribute, error)
      raise ActiveRecord::RecordInvalid, block
    end
  end
end
