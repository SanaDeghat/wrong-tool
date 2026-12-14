# Where a prize ships to, for what it costs to get it there (Console#price_for): the same console is more hours
# where shipping, tax and customs add to its price, and local shops charge differently for the big ones. Yours comes
# from your address's country (User::Shopper#region); without an address it's the United States, as the shop was
# before regions. Gift cards are digital, so they're the same everywhere.
module Region
  DEFAULT = "us"

  NAMES = { "us" => "United States", "ca" => "Canada", "uk" => "United Kingdom", "eu" => "Europe", "au" => "Australia",
            "in" => "India", "xx" => "Rest of world" }.freeze

  # DRAFT, for review: what getting a console there adds to its maker's US price (shipping, VAT or GST, customs and
  # the handling fee carriers charge), as one multiplier a region. Console's `regional:` overrides it where a local
  # shop's price is known.
  MULTIPLIERS = { "us" => 1.0, "ca" => 1.1, "au" => 1.12, "uk" => 1.22, "eu" => 1.25, "xx" => 1.3, "in" => 1.45 }.freeze

  # Countries as Hack Club Auth gives them (ISO two-letter codes; a few names, in case), to their region. The EU's
  # region is its members plus the neighbours that ship and tax about the same (Norway, Switzerland, Iceland,
  # Liechtenstein).
  EU = %w[AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE NO CH IS LI].freeze
  COUNTRIES = { "US" => "us", "USA" => "us", "UNITED STATES" => "us", "UNITED STATES OF AMERICA" => "us", "PR" => "us",
                "CA" => "ca", "CANADA" => "ca",
                "GB" => "uk", "UK" => "uk", "UNITED KINGDOM" => "uk",
                "AU" => "au", "AUSTRALIA" => "au", "NZ" => "au", "NEW ZEALAND" => "au",
                "IN" => "in", "INDIA" => "in",
                "GERMANY" => "eu", "FRANCE" => "eu", "SPAIN" => "eu", "ITALY" => "eu", "NETHERLANDS" => "eu", "IRELAND" => "eu",
                "POLAND" => "eu", "SWEDEN" => "eu" }.merge(EU.index_with("eu")).freeze

  def self.ids = NAMES.keys

  def self.valid?(id) = NAMES.key?(id.to_s)

  # "eu", for "DE" or "Germany". A country we don't place is the rest of the world; no country is the default.
  def self.for_country(country)
    country = country.to_s.strip.upcase
    return DEFAULT if country.empty?

    COUNTRIES.fetch(country, "xx")
  end

  def self.name(id) = NAMES.fetch(id.to_s)

  def self.multiplier(id) = MULTIPLIERS.fetch(id.to_s)
end
