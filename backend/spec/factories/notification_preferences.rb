FactoryBot.define do
  factory :notification_preference do
    user
    kind { "checkin_received" }
    channel { "email" }
    enabled { false }
  end
end
