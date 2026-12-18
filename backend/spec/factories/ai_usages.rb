# frozen_string_literal: true

FactoryBot.define do
  factory :ai_usage do
    organization
    model { "claude-haiku-5-5" }
    input_tokens { 1000 }
    output_tokens { 500 }
    cost_usd { 0.00035 }
  end
end
