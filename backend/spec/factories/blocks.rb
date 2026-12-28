FactoryBot.define do
  # NUTRI-046: a training session block by default; `:week` / `:program`
  # for composites. NUTRI-047: `:meal`, `:nutrition_day`, `:nutrition_week`.
  # Pass `organization:` to share one across blocks.
  factory :block do
    organization
    kind { "training_session" }
    sequence(:name) { |n| "Block #{n}" }
    status { "draft" }

    trait :published do
      status { "published" }
    end

    # NUTRI-114: a published global template (the default status of the trait
    # can be overridden with `status: "draft"`).
    trait :global do
      organization { nil }
      status { "published" }
      sequence(:catalog_key) { |n| "template-#{n}" }
    end

    trait :week do
      kind { "training_week" }
    end

    trait :program do
      kind { "training_program" }
    end

    trait :meal do
      kind { "meal" }
    end

    trait :nutrition_day do
      kind { "nutrition_day" }
    end

    trait :nutrition_week do
      kind { "nutrition_week" }
    end
  end

  # A recipe row of a nutrition day (NUTRI-047).
  factory :block_recipe do
    block factory: %i[block nutrition_day]
    recipe
    position { 0 }
    servings { 1.0 }
    meal_type { "lunch" }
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
