# Seeds the WoW housing decor crafting data from db/seed_data.json, which is the
# authoritative House Decor recipe data harvested from the Blizzard API
# (regenerate with `bin/rails blizzard:harvest`).
#
# This is an authoritative rebuild: items are replaced to match the API exactly (so
# corrections — missing lumber, quantities, professions, spelling — flow through). Your
# "already have it" flags are preserved by matching (name, profession, expansion); any
# that can't be matched after a data change are reported at the end so you can re-flag.
# Reagent rows (and their cached prices) are kept; reagent item IDs come straight from
# the recipe data now, so no name-search guessing is needed.

require "json"

data = JSON.parse(Rails.root.join("db", "seed_data.json").read)

def owned_key(name, profession, expansion_short)
  [ name.to_s.strip.downcase.tr("’", "'"), profession, expansion_short ]
end

ActiveRecord::Base.transaction do
  expansions_by_short = {}
  data["expansions"].each do |e|
    exp = Expansion.find_or_initialize_by(slug: e["slug"])
    exp.update!(
      name: e["name"], short: e["short"], position: e["position"],
      lumber_name: e["lumber_name"], lumber_achievement_qty: e["lumber_achievement_qty"]
    )
    expansions_by_short[e["short"]] = exp
  end

  # Remember what you already have, then rebuild the item set from scratch.
  owned = Item.includes(:expansion).where(bought: true)
              .map { |i| owned_key(i.name, i.profession, i.expansion.short) }.to_set
  ItemReagent.delete_all
  Item.delete_all

  reagent_by_name = Reagent.all.index_by(&:name)
  reapplied = 0

  data["items"].each do |i|
    exp = expansions_by_short.fetch(i["expansion"])
    key = owned_key(i["name"], i["profession"], i["expansion"])
    already_have = owned.include?(key)
    reapplied += 1 if already_have

    item = Item.create!(name: i["name"], expansion: exp, profession: i["profession"],
                        blizzard_item_id: i["crafted_item_id"], bought: already_have)

    rows = i["reagents"].map do |r|
      reagent = reagent_by_name[r["name"]] ||= Reagent.create!(name: r["name"])
      # Authoritative item id from the recipe; clear any stale cached price if it changed.
      if r["item_id"] && reagent.blizzard_item_id != r["item_id"]
        reagent.update_columns(blizzard_item_id: r["item_id"], unit_price_copper: nil, price_updated_at: nil)
      end
      { item_id: item.id, reagent_id: reagent.id, quantity: r["quantity"],
        created_at: Time.current, updated_at: Time.current }
    end
    ItemReagent.insert_all(rows) if rows.any?
  end

  new_keys = data["items"].map { |i| owned_key(i["name"], i["profession"], i["expansion"]) }.to_set
  unmatched = owned - new_keys

  puts "Seeded #{Expansion.count} expansions, #{Item.count} items, #{Reagent.count} reagents, #{ItemReagent.count} item-reagent links."
  puts "Owned flags: #{owned.size} found, #{reapplied} re-applied."
  if unmatched.any?
    puts "#{unmatched.size} owned flag(s) could not be matched to the new data (re-flag these):"
    unmatched.sort.each { |k| puts "  - [#{k[2]}/#{k[1]}] #{k[0]}" }
  end
end
