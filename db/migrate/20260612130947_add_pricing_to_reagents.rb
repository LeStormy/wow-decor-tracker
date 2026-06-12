class AddPricingToReagents < ActiveRecord::Migration[8.0]
  def change
    add_column :reagents, :blizzard_item_id, :integer
    add_index :reagents, :blizzard_item_id
    add_column :reagents, :unit_price_copper, :integer
    add_column :reagents, :price_updated_at, :datetime
  end
end
