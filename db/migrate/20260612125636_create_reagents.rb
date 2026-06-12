class CreateReagents < ActiveRecord::Migration[8.0]
  def change
    create_table :reagents do |t|
      t.string :name

      t.timestamps
    end
    add_index :reagents, :name, unique: true
  end
end
