# frozen_string_literal: true

require "rails_helper"

# Engine gate (NUTRI-044): a client whose coach plans for them (active link,
# engine_plans off) can't generate plans; it works again when the coach
# enables the engine or the link ends.
RSpec.describe "Coach-managed plan generation", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }
  let!(:link) { create(:coach_client, :active, client: user) }

  before do
    create(:profile, user: user, goal: "strength", sport: "strength",
                     level: "intermediate", days_per_week: 3, equipment: "gym")
    3.times { create(:exercise, type: "strength", sport: "strength", level: "intermediate", equipment: "gym") }
    5.times { |i| create(:recipe, kcal: 300 + (i * 80)) }
  end

  %w[training-plans nutrition-plans].each do |resource|
    describe "POST /v1/#{resource}/generate" do
      it "returns 409 and generates nothing" do
        post "/v1/#{resource}/generate", headers: headers, as: :json

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body["error"]).to eq(I18n.t("errors.coach_managed_plans"))
        expect(user.training_plans.count + user.nutrition_plans.count).to eq(0)
      end

      it "generates again when the coach enables the engine" do
        link.update!(engine_plans: true)

        post "/v1/#{resource}/generate", headers: headers, as: :json

        expect(response).to have_http_status(:created)
      end

      it "generates again once the link is archived" do
        link.update!(status: "archived", archived_at: Time.current)

        post "/v1/#{resource}/generate", headers: headers, as: :json

        expect(response).to have_http_status(:created)
      end
    end
  end

  # NUTRI-048: with the engine on, a week a coach wrote on the calendar is
  # never overwritten by a generation asked for that week.
  describe "a week a coach wrote, with the engine enabled" do
    before { link.update!(engine_plans: true) }

    it "returns 409 for training and leaves the coach plan untouched" do
      plan = create(:training_plan, user: user, week: 1, origin: "coach")
      session = create(:session, training_plan: plan, day: 2)

      post "/v1/training-plans/generate", params: { week: 1 }, headers: headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.coach_plan_protected"))
      expect(plan.reload.sessions.pluck(:id)).to eq([ session.id ])
    end

    it "returns 409 for nutrition and leaves the coach plan untouched" do
      plan = create(:nutrition_plan, user: user, week: 1, origin: "coach", target_kcal: nil)
      meal = create(:meal, nutrition_plan: plan, day: 1)

      post "/v1/nutrition-plans/generate", params: { week: 1 }, headers: headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.coach_plan_protected"))
      expect(plan.reload).to have_attributes(target_kcal: nil)
      expect(plan.meals.pluck(:id)).to eq([ meal.id ])
    end
  end
end
