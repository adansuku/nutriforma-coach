# frozen_string_literal: true

module Backoffice
  # User support: list, view profile/progress, change subscription.
  class UsersController < BaseController
    before_action :set_user, only: %i[show subscription]

    def index
      @users = User.order(created_at: :desc)
    end

    def show
      @profile = @user.profile
      @coach_link = @user.active_coach_link
      @recent_checkins = @user.checkins.order(week: :desc).limit(5)
      @memberships = @user.memberships.includes(:organization).order(:created_at)
    end

    def subscription
      authorize @user, policy_class: AdminPolicy
      if @user.update(subscription: params.require(:user).require(:subscription))
        redirect_to backoffice_user_path(@user), notice: t("backoffice.users.subscription_updated")
      else
        redirect_to backoffice_user_path(@user), alert: t("backoffice.users.subscription_update_failed")
      end
    end

    private

    def set_user
      @user = User.find(params[:id])
    end
  end
end
