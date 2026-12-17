FactoryBot.define do
  # NUTRI-046: a training session block by default; `:week` / `:program`
  # for composites. Pass `organization:` to share one across blocks.
  factory :block do
    organization
    kind { "training_session" }
    sequence(:name) { |n| "Block #{n}" }
    status { "draft" }

    trait :published do
      status { "published" }
    end

    trait :week do
      kind { "training_week" }
    end

    trait :program do
      kind { "training_program" }
    end
  end

  factory :block_exercise do
    block
    exercise
    position { 0 }
    sets { 3 }
    reps { "8-10" }
    rest_seconds { 90 }
  end

  factory :block_slot do
    parent_block factory: %i[block week]
    child_block { association :block, organization: parent_block.organization }
    day_offset { 0 }
    position { 0 }
  end
end
