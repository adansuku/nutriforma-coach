class CreateSubstitutions < ActiveRecord::Migration[8.0]
  def change
    create_table :substitutions, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :type
      t.uuid :entity_id
      t.uuid :original_id
      t.uuid :new_id
      t.string :reason
      t.string :source

      t.timestamps
    end
  end
end
