# frozen_string_literal: true

module Backoffice
  # Admin home: a quick overview of the catalog and users.
  class DashboardController < BaseController
    def index
      @stats = {
        recipes: Recipe.count,
        recipes_published: Recipe.published.count,
        exercises: Exercise.count,
        exercises_published: Exercise.published.count,
        foods: Food.count,
        users: User.count,
        pending_ai: Recipe.where.not(ai_origin: nil).draft.count +
                    Exercise.where.not(ai_origin: nil).draft.count
      }
      @recent_users = User.order(created_at: :desc).limit(5)
      @recent_checkins = Checkin.includes(:user).order(created_at: :desc).limit(5)
    end
  end
end
