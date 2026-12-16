FactoryBot.define do
  factory :completion do
    user
    kind { "session" }
    entity_id { SecureRandom.uuid }
    plan_id { SecureRandom.uuid }
    week { 1 }
    day { 1 }
    source { "user" }
    completed_at { Time.current }
  end
end
