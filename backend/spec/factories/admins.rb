FactoryBot.define do
  factory :admin do
    sequence(:email) { |n| "admin#{n}@test.com" }
    password { "password123" }
    name { "Test Admin" }
    role { "operator" }
  end
end
