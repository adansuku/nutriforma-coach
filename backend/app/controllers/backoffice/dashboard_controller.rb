# frozen_string_literal: true

module Backoffice
  # Admin home: a quick overview of the global catalog (organizations'
  # private libraries are not staff content, NUTRI-045) and users.
  class DashboardController < BaseController
    def index
      @stats = {
        recipes: Recipe.global.count,
        recipes_published: Recipe.global.published.count,
        exercises: Exercise.global.count,
        exercises_published: Exercise.global.published.count,
        foods: Food.global.count,
        users: User.count,
        pending_ai: pending_ai_count
      }
      @recent_users = User.order(created_at: :desc).limit(5)
      @recent_checkins = Checkin.includes(:user).order(created_at: :desc).limit(5)
    end
  end
end
