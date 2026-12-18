# frozen_string_literal: true

# NUTRI-055: per-organization override of the monthly AI token quota. NULL
# means the default (config/ai.yml, AI_MONTHLY_TOKEN_LIMIT). Additive.
class AddAiMonthlyTokenLimitToOrganizations < ActiveRecord::Migration[8.0]
  def change
    add_column :organizations, :ai_monthly_token_limit, :integer
  end
end
