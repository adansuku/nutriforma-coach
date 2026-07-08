FactoryBot.define do
  factory :injury do
    profile
    area { "knee" }
    note { "mild discomfort" }
  end
end
