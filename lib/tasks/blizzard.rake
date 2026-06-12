namespace :blizzard do
  desc "Resolve reagent item IDs and refresh Auction House commodity prices"
  task sync: :environment do
    sync = Blizzard::Sync.new(logger: ->(msg) { puts msg })
    sync.run
    puts "Done."
  rescue Blizzard::Client::MissingCredentials => e
    abort "Missing credentials: #{e.message}"
  end

  desc "Only resolve missing item IDs for reagents and items (no price fetch)"
  task resolve: :environment do
    Blizzard::Sync.new(logger: ->(msg) { puts msg }).resolve_item_ids
  end

  desc "Harvest authoritative House Decor recipes from the API into db/seed_data.json"
  task harvest: :environment do
    require "json"
    path = Rails.root.join("db", "seed_data.json")
    existing = JSON.parse(File.read(path))
    items = Blizzard::RecipeHarvester.new(logger: ->(msg) { puts msg }).harvest
    abort "Harvest returned no items — aborting (seed_data.json left untouched)." if items.empty?

    # Modern recipes (Dragonflight+) expose only lumber as a fixed reagent; the rest are
    # choosable "modified crafting" slots the API doesn't enumerate as reagents. Supplement
    # those lumber-only items with the concrete non-lumber reagents from the community article.
    article_path = Rails.root.join("db", "seed_data.article.bak.json")
    if File.exist?(article_path)
      norm = ->(s) { s.to_s.strip.downcase.tr("’", "'") }
      art_by_name = JSON.parse(File.read(article_path))["items"].group_by { |i| norm.call(i["name"]) }
      supplemented = 0
      items.each do |item|
        next unless item["reagents"].all? { |r| r["name"].to_s.include?("Lumber") }
        matches = art_by_name[norm.call(item["name"])]
        art = matches&.find { |m| m["profession"] == item["profession"] } || matches&.first
        extra = art ? art["reagents"].reject { |r| r["name"].to_s.include?("Lumber") } : []
        next if extra.empty?
        item["reagents"] += extra.map { |r| r.slice("name", "quantity").merge("item_id" => nil, "source" => "article") }
        supplemented += 1
      end
      puts "Supplemented #{supplemented} lumber-only items with article reagents."
    end

    # Highest-priority manual overrides (exact reagents+quantities sourced from Wowhead's
    # createdby data) for items the API/article can't cover — mostly brand-new Midnight
    # decor whose reagents live in modified-crafting slots the API omits.
    manual_path = Rails.root.join("db", "manual_reagents.json")
    if File.exist?(manual_path)
      manual = JSON.parse(File.read(manual_path))
      norm = ->(s) { s.to_s.strip.downcase.tr("’", "'") }
      manual_by_name = manual.transform_keys { |k| norm.call(k) }
      overridden = 0
      items.each do |item|
        reags = manual_by_name[norm.call(item["name"])]
        next unless reags
        item["reagents"] = reags.map { |r| r.merge("source" => "wowhead") }
        overridden += 1
      end
      puts "Applied #{overridden} manual (Wowhead) reagent overrides."
    end

    data = { "expansions" => existing["expansions"], "items" => items }
    File.write(path, JSON.pretty_generate(data))
    puts "Wrote #{items.size} items to #{path} (expansions block preserved)."
  end

  desc "Force re-resolve ALL item IDs (use after fixing name typos) then refresh prices"
  task resync: :environment do
    sync = Blizzard::Sync.new(logger: ->(msg) { puts msg })
    sync.resolve_item_ids(only_missing: false)
    sync.update_prices
    puts "Done."
  end

  desc "Only refresh prices: region commodity reagents + realm finished-item buyouts"
  task prices: :environment do
    Blizzard::Sync.new(logger: ->(msg) { puts msg }).update_prices
  end

  desc "Mark items owned from your character's in-game decor collection (additive)"
  task decor: :environment do
    Blizzard::Sync.new(logger: ->(msg) { puts msg }).update_decor_ownership
  end
end
