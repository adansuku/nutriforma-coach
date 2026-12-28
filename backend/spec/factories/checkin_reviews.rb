FactoryBot.define do
  factory :checkin_review do
    checkin
    coach_client factory: %i[coach_client active]
  end
end
