# frozen_string_literal: true

# NUTRI-022: a user can be vegan AND gluten-free at once — diet_prefs needs
# to hold several values, like foods.allergens/recipes.tags already do.
# allergies moves to the same array type for consistency. No real data to
# convert: both columns are empty in every current environment.
class ChangeDietPrefsToArrayOnProfiles < ActiveRecord::Migration[8.0]
  def up
    change_column :profiles, :diet_prefs, :string, array: true, default: [],
                                                     using: "coalesce(string_to_array(diet_prefs, ','), ARRAY[]::varchar[])"
    change_column :profiles, :allergies, :string, array: true, default: [],
                                                    using: "coalesce(string_to_array(allergies, ','), ARRAY[]::varchar[])"
    change_column_null :profiles, :diet_prefs, false
    change_column_null :profiles, :allergies, false
  end

  def down
    change_column_null :profiles, :diet_prefs, true
    change_column_null :profiles, :allergies, true
    change_column :profiles, :diet_prefs, :string, array: false, default: nil, using: "array_to_string(diet_prefs, ',')"
    change_column :profiles, :allergies, :string, array: false, default: nil, using: "array_to_string(allergies, ',')"
  end
end
