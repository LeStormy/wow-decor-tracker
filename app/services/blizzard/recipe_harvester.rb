module Blizzard
  # Pulls every "House Decor" recipe from Blizzard's profession API and returns the
  # authoritative item list (name, profession, expansion, crafted item id, reagents with
  # item ids + quantities). This is the source of truth that replaces the article data.
  class RecipeHarvester
    CRAFT_PROFESSIONS = {
      "Alchemy" => 171, "Blacksmithing" => 164, "Enchanting" => 333, "Engineering" => 202,
      "Inscription" => 773, "Jewelcrafting" => 755, "Leatherworking" => 165,
      "Tailoring" => 197, "Cooking" => 185
    }.freeze

    # Maps a skill-tier's expansion label to our canonical expansion short name.
    TIER_TO_EXPANSION = {
      "Classic" => "Classic", "Outland" => "Outland", "Northrend" => "Northrend",
      "Cataclysm" => "Cataclysm", "Pandaria" => "Pandaria", "Draenor" => "Draenor",
      "Legion" => "Legion", "Shadowlands" => "Shadowlands",
      "Dragon Isles" => "Dragonflight", "Khaz Algar" => "War Within", "Midnight" => "Midnight"
    }.freeze

    def initialize(client: Client.new, logger: nil)
      @client = client
      @logger = logger || ->(_msg) {}
    end

    def harvest
      items = []
      seen_recipes = {}
      CRAFT_PROFESSIONS.each do |prof_name, prof_id|
        prof = get("/data/wow/profession/#{prof_id}")
        (prof["skill_tiers"] || []).each do |tier_ref|
          expansion = tier_to_expansion(tier_ref["name"], prof_name)
          next unless expansion

          tier = get("/data/wow/profession/#{prof_id}/skill-tier/#{tier_ref['id']}")
          decor_recipes = (tier["categories"] || [])
            .select { |cat| cat["name"].to_s.match?(/House Decor|Housing|Decor/i) }
            .flat_map { |cat| cat["recipes"] || [] }

          next if decor_recipes.empty?
          log "#{prof_name} / #{expansion}: #{decor_recipes.size} decor recipes"

          decor_recipes.each do |recipe_ref|
            next if seen_recipes[recipe_ref["id"]]
            seen_recipes[recipe_ref["id"]] = true
            item = build_item(recipe_ref, prof_name, expansion)
            items << item if item
          end
        end
      end
      log "Harvested #{items.size} House Decor items."
      items
    end

    private

    def build_item(recipe_ref, prof_name, expansion)
      recipe = get("/data/wow/recipe/#{recipe_ref['id']}")
      reagents = (recipe["reagents"] || []).map do |rg|
        { "name" => rg.dig("reagent", "name"), "item_id" => rg.dig("reagent", "id"),
          "quantity" => rg["quantity"] }
      end.select { |r| r["name"].present? }
      return nil if reagents.empty?

      {
        "name" => (recipe["name"].presence || recipe_ref["name"]),
        "expansion" => expansion,
        "profession" => prof_name,
        "recipe_id" => recipe_ref["id"],
        "crafted_item_id" => recipe.dig("crafted_item", "id"),
        "reagents" => reagents
      }
    end

    # "Classic Tailoring" -> "Classic"; "Dragon Isles Tailoring" -> "Dragonflight";
    # "Kul Tiran Tailoring / Zandalari Tailoring" -> "Battle for Azeroth".
    def tier_to_expansion(tier_name, prof_name)
      base = tier_name.to_s.sub(/\s+#{Regexp.escape(prof_name)}.*\z/, "").strip
      return "Battle for Azeroth" if base.match?(/Kul Tiran|Zandalari/)
      TIER_TO_EXPANSION[base]
    end

    def get(path) = @client.get_data(path)
    def log(msg) = @logger.call(msg)
  end
end
