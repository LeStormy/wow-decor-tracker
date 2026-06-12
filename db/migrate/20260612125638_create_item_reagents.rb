class CreateItemReagents < ActiveRecord::Migration[8.0]
  def change
    create_table :item_reagents do |t|
      t.references :item, null: false, foreign_key: true
      t.references :reagent, null: false, foreign_key: true
      t.integer :quantity, null: false, default: 1

      t.timestamps
    end
  end
end
