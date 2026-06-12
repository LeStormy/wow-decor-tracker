class CreateItems < ActiveRecord::Migration[8.0]
  def change
    create_table :items do |t|
      t.string :name
      t.string :profession
      t.boolean :bought, null: false, default: false
      t.references :expansion, null: false, foreign_key: true
      t.string :notes

      t.timestamps
    end
  end
end
