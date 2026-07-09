FactoryBot.define do
  factory :adjustment do
    checkin
    date { Date.new(2026, 1, 12) }
    delta_kcal { -150 }
    delta_volume { 0.0 }
    notes { "R1 applied" }
    rule { "R1" }
  end
end
