FactoryBot.define do
  factory :session_feedback do
    user
    session_id { SecureRandom.uuid }
    plan_id { SecureRandom.uuid }
  end
end
