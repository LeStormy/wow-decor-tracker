require "net/http"
require "json"
require "uri"

module Blizzard
  # Thin wrapper over the Battle.net OAuth + WoW Game Data APIs.
  # Used only from the `blizzard:sync` rake task, never on web requests.
  class Client
    class Error < StandardError; end
    class MissingCredentials < Error; end

    TOKEN_URL = "https://oauth.battle.net/token".freeze

    attr_reader :region, :locale

    def initialize(region: ENV["BLIZZARD_REGION"], locale: ENV["BLIZZARD_LOCALE"],
                   client_id: ENV["BLIZZARD_CLIENT_ID"], client_secret: ENV["BLIZZARD_CLIENT_SECRET"])
      @region = (region || "eu").downcase
      @locale = locale.presence || "en_US"
      @client_id = client_id
      @client_secret = client_secret
      if @client_id.blank? || @client_secret.blank?
        raise MissingCredentials, "Set BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET in your .env file."
      end
    end

    def api_host = "https://#{region}.api.blizzard.com"
    def dynamic_namespace = "dynamic-#{region}"
    def static_namespace = "static-#{region}"

    # OAuth client-credentials token (valid ~24h). Fetched once per client instance.
    def token
      @token ||= begin
        uri = URI(TOKEN_URL)
        req = Net::HTTP::Post.new(uri)
        req.basic_auth(@client_id, @client_secret)
        req.set_form_data("grant_type" => "client_credentials")
        body = perform(uri, req)
        JSON.parse(body).fetch("access_token")
      end
    end

    # Search the static item index by exact localized name. Returns an item id or nil.
    # Results come back in relevance order (do NOT sort by id — that buries the exact
    # match past the page limit for common-word names like "Volatile Fire"). We take the
    # first exact name match, which is the most relevant (current retail) item.
    def resolve_item_id(name)
      data = get("/data/wow/search/item", namespace: static_namespace,
                 params: { "name.#{locale}" => name, "_pageSize" => 100 })
      wanted = normalize(name)
      (data["results"] || []).each do |r|
        loc = r.dig("data", "name", locale) || r.dig("data", "name")
        return r.dig("data", "id") if normalize(loc) == wanted
      end
      nil
    end

    # Resolve a realm slug to its connected-realm id (auctions are grouped by it).
    def connected_realm_id(slug)
      realm = get("/data/wow/realm/#{slug}", namespace: dynamic_namespace)
      realm.dig("connected_realm", "href").to_s[%r{connected-realm/(\d+)}, 1]&.to_i
    end

    # Realm-specific auctions (finished, non-commodity items like housing decor).
    # Returns { item_id => lowest per-unit buyout in copper } for auctions with a buyout.
    def realm_floor_prices(connected_realm_id)
      data = get("/data/wow/connected-realm/#{connected_realm_id}/auctions", namespace: dynamic_namespace)
      floors = {}
      (data["auctions"] || []).each do |a|
        id = a.dig("item", "id")
        buyout = a["buyout"] || a["unit_price"]
        next unless id && buyout
        unit = a["quantity"].to_i > 1 ? buyout / a["quantity"] : buyout
        floors[id] = unit if floors[id].nil? || unit < floors[id]
      end
      floors
    end

    # Region-wide commodity auctions. Returns { item_id => lowest_unit_price_copper }.
    def commodity_floor_prices
      data = get("/data/wow/auctions/commodities", namespace: dynamic_namespace)
      floors = {}
      (data["auctions"] || []).each do |a|
        id = a.dig("item", "id")
        price = a["unit_price"]
        next unless id && price
        floors[id] = price if floors[id].nil? || price < floors[id]
      end
      floors
    end

    # Public game-data GET (defaults to the static namespace used by profession/recipe/item data).
    def get_data(path, namespace: static_namespace, params: {})
      get(path, namespace: namespace, params: params)
    end

    # Names of every housing decor the character has collected (its public profile).
    def decor_collected(realm_slug, character_name)
      data = get("/profile/wow/character/#{realm_slug}/#{character_name.downcase}/collections/decor",
                 namespace: "profile-#{region}")
      (data["decor_collected"] || []).filter_map { |e| e.dig("decor", "name") }
    end

    private

    # Case/whitespace/apostrophe-insensitive name key for matching item names.
    def normalize(str)
      str.to_s.strip.downcase.tr("’", "'")
    end

    def get(path, namespace:, params: {})
      uri = URI("#{api_host}#{path}")
      uri.query = URI.encode_www_form(params.merge("namespace" => namespace, "locale" => locale))
      req = Net::HTTP::Get.new(uri)
      req["Authorization"] = "Bearer #{token}"
      JSON.parse(perform(uri, req))
    end

    def perform(uri, req, attempt: 1)
      res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 120) { |http| http.request(req) }
      case res
      when Net::HTTPSuccess
        res.body
      when Net::HTTPTooManyRequests
        raise Error, "Rate limited" if attempt > 3
        sleep(2 * attempt)
        perform(uri, req, attempt: attempt + 1)
      else
        raise Error, "#{uri.host} responded #{res.code}: #{res.body.to_s[0, 200]}"
      end
    end
  end
end
