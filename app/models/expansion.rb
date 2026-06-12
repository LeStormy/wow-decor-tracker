class Expansion < ApplicationRecord
  has_many :items, dependent: :destroy

  scope :chronological, -> { order(:position) }

  def to_param = slug

  # All items belonging to this expansion that still need crafting (not bought).
  def items_to_craft
    items.where(bought: false)
  end

  # One aggregated reagent line in the shopping list, with Auction House pricing.
  ShoppingLine = Struct.new(:name, :quantity, :unit_price_copper, keyword_init: true) do
    def priced? = !unit_price_copper.nil?
    def line_total_copper = priced? ? quantity * unit_price_copper : nil
  end

  # Aggregated reagents needed to craft every not-yet-bought item in this expansion,
  # sorted by quantity desc then name. The expansion's own (account-bound, unsellable)
  # lumber is excluded here — reported separately via #lumber_needed.
  def shopping_list
    ItemReagent
      .joins(:item, :reagent)
      .where(items: { expansion_id: id, bought: false })
      .group("reagents.name", "reagents.unit_price_copper")
      .sum(:quantity)
      .map { |(name, price), qty| ShoppingLine.new(name: name, quantity: qty, unit_price_copper: price) }
      .reject { |line| line.name == lumber_name }
      .sort_by { |line| [ -line.quantity, line.name ] }
  end

  # Total copper to buy every priced reagent on the shopping list (lumber excluded).
  def shopping_list_total_copper
    shopping_list.sum { |line| line.line_total_copper.to_i }
  end

  # Most recent time any reagent in this expansion had its price refreshed.
  def prices_updated_at
    Reagent.joins(item_reagents: :item)
           .where(items: { expansion_id: id })
           .maximum(:price_updated_at)
  end

  # How much lumber to actually farm. Without the gathering achievement you must fell at
  # least 250 (the achievement floor); with it earned, only what's left to craft.
  def lumber_to_farm
    lumber_achievement_earned ? lumber_needed : [ lumber_achievement_qty, lumber_needed ].max
  end

  # Quantity of this expansion's signature lumber required purely for crafting
  # the not-yet-bought items (separate from the 250 achievement floor).
  def lumber_needed
    ItemReagent
      .joins(:item, :reagent)
      .where(items: { expansion_id: id, bought: false }, reagents: { name: lumber_name })
      .sum(:quantity)
  end

  def items_count = items.count
  def bought_count = items.where(bought: true).count
end
