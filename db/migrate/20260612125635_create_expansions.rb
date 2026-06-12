class CreateExpansions < ActiveRecord::Migration[8.0]
  def change
    create_table :expansions do |t|
      t.string :name
      t.string :short
      t.string :slug
      t.integer :position
      t.string :lumber_name
      t.integer :lumber_achievement_qty

      t.timestamps
    end
    add_index :expansions, :slug
  end
end
