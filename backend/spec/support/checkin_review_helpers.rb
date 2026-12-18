# frozen_string_literal: true

# NUTRI-061: a coached client and their check-ins.
module CheckinReviewHelpers
  def coached_link(engine_plans:, organization: create(:organization), **attributes)
    link = create(:coach_client, :active, organization: organization, engine_plans: engine_plans, **attributes)
    create(:profile, user: link.client, goal: "lose_fat") unless link.client.profile
    link
  end

  # An R-rule proposal is forced so specs don't depend on the engine defaults.
  def pending_review(link, delta_kcal: -10, delta_volume: -0.3, rule: "R2", week: 1)
    checkin = create(:checkin, user: link.client, week: week)
    create(:checkin_review, checkin: checkin, coach_client: link, delta_kcal: delta_kcal, delta_volume: delta_volume,
                            rule: rule, notes: ("Engine note" if rule))
  end
end

RSpec.configure { |config| config.include CheckinReviewHelpers }
