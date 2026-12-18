FactoryBot.define do
  factory :conversation do
    coach_client factory: %i[coach_client active]
  end

  factory :message do
    conversation
    sender { conversation.coach_client.coach }
    body { "Nice work this week" }
  end
end
