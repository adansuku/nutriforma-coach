FactoryBot.define do
  factory :substitution do
    user
    type { "exercise" }
    entity_id { SecureRandom.uuid }
    original_id { SecureRandom.uuid }
    new_id { SecureRandom.uuid }
    reason { "disliked" }
    source { "user" }
  end
end
