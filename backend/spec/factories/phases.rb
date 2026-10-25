FactoryBot.define do
  factory :phase do
    goal
    phase_type { "base" }
    starts_on { Date.current }
    ends_on { 4.weeks.from_now.to_date }
    volume_multiplier { 1.0 }
    intensity_note { "moderate" }
    carb_band { "medium" }
  end
end
