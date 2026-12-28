class CreateAdmins < ActiveRecord::Migration[8.0]
  def change
    create_table :admins, id: :uuid do |t|
      t.string :email
      t.string :name
      t.string :role

      t.timestamps
    end
  end
end
