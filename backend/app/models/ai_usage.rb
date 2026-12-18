# frozen_string_literal: true

# Tokens and estimated cost (USD) of one AI call (NUTRI-055). Rows are never
# updated; the monthly quota sums them (Ai::Quota). `organization_id` NULL
# is staff usage (global content), recorded but never limited.
class AiUsage < ApplicationRecord
  belongs_to :organization, optional: true
  belongs_to :ai_generation, optional: true
  # Image usage (NUTRI-058): 0 tokens, only the cost.
  belongs_to :image_generation, optional: true

  validates :model, presence: true
  validates :input_tokens, :output_tokens, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :cost_usd, numericality: { greater_than_or_equal_to: 0 }

  scope :in_month, ->(time) { where(created_at: time.all_month) }

  def self.total_tokens
    sum("input_tokens + output_tokens")
  end
end
