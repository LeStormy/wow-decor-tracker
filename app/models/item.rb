class Item < ApplicationRecord
  belongs_to :expansion
  has_many :item_reagents, dependent: :destroy
  has_many :reagents, through: :item_reagents

  scope :to_craft, -> { where(bought: false) }
  scope :purchased, -> { where(bought: true) }
  scope :ordered, -> { order(:profession, :name) }

  def toggle_bought!
    update!(bought: !bought)
  end

  # Tool/station requirements parsed from the source notes, e.g. "Anvil".
  def note_list
    notes.to_s.split("|").map(&:strip).reject(&:blank?)
  end

  # Auction House cost to buy this item's reagents (account-bound lumber excluded —
  # it can't be bought, only farmed). Returns copper for the priced reagents.
  # Iterates the (preloaded by the controller) item_reagents to avoid extra queries.
  def craft_cost_copper
    item_reagents.sum do |ir|
      next 0 if ir.reagent.name == expansion.lumber_name
      price = ir.reagent.unit_price_copper
      price ? price * ir.quantity : 0
    end
  end

  # True when every non-lumber reagent has a known price (so the cost is complete).
  def fully_priced?
    item_reagents.all? do |ir|
      ir.reagent.name == expansion.lumber_name || ir.reagent.unit_price_copper.present?
    end
  end

  # True when the finished item is listed on your realm AH for less than it costs to
  # buy its reagents — i.e. just buy it instead of crafting. Only trusted when the
  # craft cost is complete (no unpriced reagents).
  def cheaper_to_buy?
    ah_price_copper.present? && fully_priced? && ah_price_copper < craft_cost_copper
  end

  # Copper saved by buying the finished item instead of crafting (nil unless cheaper).
  def buy_savings_copper
    cheaper_to_buy? ? craft_cost_copper - ah_price_copper : nil
  end
end
