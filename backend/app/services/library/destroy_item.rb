# frozen_string_literal: true

module Library
  # Deletes an organization's private library item (NUTRI-045) unless
  # something still uses it: a plan (session_exercises → exercise,
  # meals → recipe) or a recipe (recipe_foods → food). Those rows are never
  # touched; the database foreign keys (and Food's restrict) refuse the
  # delete and the whole destroy is rolled back. Returns true when deleted,
  # false when the item is in use.
  module DestroyItem
    module_function

    def call(item)
      item.destroy!
      true
    rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordNotDestroyed
      false
    end
  end
end
