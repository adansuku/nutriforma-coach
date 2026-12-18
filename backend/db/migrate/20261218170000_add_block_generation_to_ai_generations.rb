# frozen_string_literal: true

# NUTRI-056: AI generation of whole blocks (sessions, weeks, programs,
# nutrition days and weeks). Additive and reversible:
#   - block_id: the root block a block generation saved (nullified when the
#     block is deleted: the generation history stays);
#   - warnings: soft-rule warnings of the generated plan
#     ([{ "code", "params" }]);
#   - the kind check constraint widened to the five block kinds (the old
#     constraint is restored on rollback).
class AddBlockGenerationToAiGenerations < ActiveRecord::Migration[8.0]
  ITEM_KINDS_CHECK = "kind IN ('exercise', 'recipe')"
  ALL_KINDS_CHECK = "kind IN ('exercise', 'recipe', 'training_session', 'training_week', 'training_program', " \
                    "'nutrition_day', 'nutrition_week')"

  def change
    add_reference :ai_generations, :block, type: :uuid, null: true, index: true,
                                           foreign_key: { on_delete: :nullify }
    add_column :ai_generations, :warnings, :jsonb, null: false, default: []

    reversible do |direction|
      direction.up { replace_kind_check(ALL_KINDS_CHECK) }
      direction.down { replace_kind_check(ITEM_KINDS_CHECK) }
    end
  end

  private

  def replace_kind_check(expression)
    remove_check_constraint :ai_generations, name: "ai_generations_kind_check"
    add_check_constraint :ai_generations, expression, name: "ai_generations_kind_check"
  end
end
