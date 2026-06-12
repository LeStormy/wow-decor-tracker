module Blizzard
  # Orchestrates resolving Blizzard item IDs and updating prices:
  #   * reagents  -> region-wide commodity floor price (what you pay to buy mats)
  #   * items     -> your realm's lowest finished-item buyout (buy-vs-craft comparison)
  # Progress is yielded to an optional logger so the rake task can print it.
  class Sync
    def initialize(client: Client.new, realm_slug: ENV["BLIZZARD_REALM_SLUG"].presence || "khaz-modan", logger: nil)
      @client = client
      @realm_slug = realm_slug
      @logger = logger || ->(_msg) {}
    end

    # Look up Blizzard item IDs for any reagents/items that don't have one yet.
    def resolve_item_ids(only_missing: true)
      resolve_scope(Reagent, "reagents", only_missing)
      resolve_scope(Item, "items", only_missing)
    end

    # Reagent prices from the region-wide commodities dump (one request).
    def update_reagent_prices
      log "Fetching region-wide commodity auctions (one request)..."
      floors = @client.commodity_floor_prices
      log "Got #{floors.size} priced commodity items. Matching against reagents..."
      now = Time.current
      updated = 0
      Reagent.where.not(blizzard_item_id: nil).find_each do |reagent|
        price = floors[reagent.blizzard_item_id]
        next unless price
        reagent.update_columns(unit_price_copper: price, price_updated_at: now)
        updated += 1
      end
      log "Updated prices for #{updated} reagents."
      updated
    end

    # Finished-item prices from your realm's auction house (one request).
    def update_item_prices
      cr_id = @client.connected_realm_id(@realm_slug)
      raise Client::Error, "Could not resolve connected-realm id for '#{@realm_slug}'" unless cr_id
      log "Fetching auctions for #{@realm_slug} (connected-realm #{cr_id})..."
      floors = @client.realm_floor_prices(cr_id)
      log "Got #{floors.size} items on the realm AH. Matching against craftable items..."
      now = Time.current
      updated = 0
      Item.where.not(blizzard_item_id: nil).find_each do |item|
        price = floors[item.blizzard_item_id]
        next unless price
        item.update_columns(ah_price_copper: price, ah_price_updated_at: now)
        updated += 1
      end
      log "Updated finished-item AH prices for #{updated} items."
      updated
    end

    def update_prices
      update_reagent_prices
      update_item_prices
    end

    # Mark items you've collected in-game as owned, from your character's decor collection.
    # Additive only: it sets bought=true on matches, never clears a flag — so your manual
    # curation can't be lost to a name-matching miss. Matched by decor name.
    def update_decor_ownership
      character = ENV["BLIZZARD_CHARACTER_NAME"].to_s.strip
      if character.empty?
        log "No BLIZZARD_CHARACTER_NAME set — skipping decor ownership sync."
        return 0
      end
      collected = @client.decor_collected(@realm_slug, character).map { |n| normalize(n) }.to_set
      log "#{character} has #{collected.size} collected decor names; matching craftable items..."
      newly = 0
      Item.where(bought: false).find_each do |item|
        next unless collected.include?(normalize(item.name))
        item.update_columns(bought: true)
        newly += 1
      end
      log "Marked #{newly} newly-owned item(s) from your decor collection."
      newly
    end

    def run
      resolve_item_ids
      update_prices
      update_decor_ownership
    end

    private

    def normalize(str) = str.to_s.strip.downcase.tr("’", "'")

    def resolve_scope(model, label, only_missing)
      scope = model.order(:name)
      scope = scope.where(blizzard_item_id: nil) if only_missing
      total = scope.count
      log "Resolving item IDs for #{total} #{label}..."
      found = 0
      scope.find_each.with_index(1) do |record, i|
        id = @client.resolve_item_id(record.name)
        if id
          record.update_columns(blizzard_item_id: id)
          found += 1
        end
        log "  [#{i}/#{total}] #{record.name} → #{id || "not found"}" if i % 25 == 0 || id.nil?
      end
      log "Resolved #{found}/#{total} #{label} to an item ID."
      found
    end

    def log(msg) = @logger.call(msg)
  end
end
