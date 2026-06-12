class AddAhPricingToItems < ActiveRecord::Migration[8.0]
  def change
    add_column :items, :blizzard_item_id, :integer
    add_index :items, :blizzard_item_id
    add_column :items, :ah_price_copper, :integer
    add_column :items, :ah_price_updated_at, :datetime
  end
end
