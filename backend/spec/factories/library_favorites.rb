FactoryBot.define do
  factory :library_favorite do
    user
    item factory: :exercise
  end
end
