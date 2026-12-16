# The consoles you can spend your hours on (Shop): what each one is, the colours it comes in, what it costs
# delivered to each region (DELIVERED), and the extras its maker sells with it (a bigger card, a bag), each priced
# as the maker prices it, so a pick here is exactly one thing to order. The two we promised (`prize`) are
# PRIZE_HOURS as they come, whatever they cost; everything else, and any extra, is its price in hours
# (Shop.hours_for). Where its store won't ship, it isn't in the shop for you (ships_to?). Onboarding has you pick one
# (Project#prize); the shop lets you change it and pick its colour (Project#prize_color) and extras
# (Project#prize_options).
class Console
  Color = Data.define(:id, :name, :hex, :clear) do
    def initialize(id:, name:, hex:, clear: false) = super

    # "transparent teal", for a sentence.
    def label = name.downcase
  end

  # One of a maker's extras: what it adds to the price (0 for what's included), and, where picking it means buying
  # from somewhere else (a gift card's store), who sells it: { name:, url: }.
  # `note`: what Clippy says when you pick it (a catch worth knowing first).
  Choice = Data.define(:id, :name, :price, :seller, :note) do
    def initialize(id:, name:, price: 0, seller: nil, note: nil) = super(id:, name:, price:, seller: seller && Vendor.new(**seller), note:)
  end

  # A choice to make, one way or another: storage, a bag. `default` is the choice you get without saying.
  Option = Data.define(:id, :label, :choices, :default) do
    def initialize(id:, label:, choices:, default: nil)
      choices = choices.map { |choice| Choice.new(**choice) }.freeze
      super(id:, label:, choices:, default: default || choices.first.id)
    end

    def choice(id) = choices.find { |choice| choice.id == id }
  end

  Vendor = Data.define(:name, :url)

  KINDS = { "handheld" => "Handheld", "clamshell" => "Clamshell", "console" => "Console", "gift_card" => "Gift card" }.freeze

  attr_reader :id, :maker, :name, :short, :kind, :screen, :blurb, :image, :alt, :url, :colors, :price, :vendor, :options

  # What each one costs delivered to a region, in US dollars, as it comes: the store's price plus its cheapest
  # shipping there, quoted at checkout on Dec 15, 2026 (Brazil stood in for the rest of the world; import tax that
  # comes due on delivery isn't in it, except ModRetro's, which includes it). The big consoles (Switch 2, PS5, Steam
  # Deck, ROG Ally) are each region's official price instead, converted at Wise's mid-market rate on Dec 16, 2026
  # (US$1 = C$1.44805, £0.784529, €0.937734, A$1.56605, ₹92.258; wise.com/rates). A region that's missing is
  # one its store won't ship to (or doesn't sell in): it isn't in the shop there. Sold out when checked (Mini Plus,
  # Pocket Classic, Flip 2): the store's shipping for what it sells like it.
  DELIVERED = {
    "rg35xx" => { "us" => 63.99, "ca" => 63.99, "uk" => 63.99, "eu" => 63.99, "au" => 63.99, "in" => 100.99, "xx" => 63.99 },
    "miyoo" => { "us" => 74.99, "ca" => 74.99, "uk" => 69.99, "eu" => 76.99, "au" => 64.99, "in" => 64.99, "xx" => 69.99 },
    # Only the US warehouse has any left.
    "rg35xxsp" => { "us" => 74.89 },
    "rg34xxsp" => { "us" => 76.99, "ca" => 76.99, "uk" => 76.99, "eu" => 76.99, "au" => 76.99, "in" => 113.99, "xx" => 76.99 },
    "miyooflip" => { "us" => 69.99, "ca" => 69.99, "uk" => 64.99, "eu" => 71.99, "au" => 59.99, "in" => 59.99, "xx" => 64.99 },
    "rg28xx" => { "us" => 48.99, "ca" => 48.99, "uk" => 48.99, "eu" => 48.99, "au" => 48.99, "in" => 85.99, "xx" => 48.99 },
    "rgdsplus" => { "us" => 109.99, "ca" => 109.99, "uk" => 109.99, "eu" => 109.99, "au" => 109.99, "in" => 152.99, "xx" => 109.99 },
    "v90s" => { "us" => 54.99, "ca" => 49.99, "uk" => 49.99, "eu" => 49.99, "au" => 49.99, "in" => 49.99, "xx" => 69.99 },
    "rpclassic" => { "us" => 125.00, "ca" => 124.00, "uk" => 124.00, "eu" => 124.00, "au" => 124.00, "in" => 117.00 },
    "chromatic" => { "us" => 154.98, "ca" => 200.77, "uk" => 179.94, "eu" => 194.75, "au" => 182.98 },
    "rpduolite" => { "us" => 175.00, "ca" => 174.00, "uk" => 174.00, "eu" => 174.00, "au" => 174.00, "in" => 167.00 },
    "rp5" => { "us" => 205.00, "ca" => 204.00, "uk" => 204.00, "eu" => 204.00, "au" => 204.00, "in" => 197.00 },
    "rpflip2" => { "us" => 215.00, "ca" => 214.00, "uk" => 214.00, "eu" => 214.00, "au" => 214.00, "in" => 207.00 },
    # Digital: the same everywhere.
    "giftcard" => { "us" => 10.00, "ca" => 10.00, "uk" => 10.00, "eu" => 10.00, "au" => 10.00, "in" => 10.00, "xx" => 10.00 },
    "pocket" => { "us" => 264.99, "ca" => 273.98, "uk" => 285.98, "eu" => 285.98, "au" => 289.98, "in" => 280.98 },
    # US$499.99, C$679.99, £419.99, €499.99, A$769.95. No official store in India.
    "switch2" => { "us" => 499.99, "ca" => 469.59, "uk" => 535.34, "eu" => 533.19, "au" => 491.65 },
    # US$649.99, C$819.99, £569.99, €649.99, A$999.95, ₹69,990.
    "ps5" => { "us" => 649.99, "ca" => 566.27, "uk" => 726.54, "eu" => 693.15, "au" => 638.52, "in" => 758.63 },
    # US$789, C$1,129, £649, €779, A$1,199. Valve doesn't sell it in India.
    "steamdeck" => { "us" => 789.00, "ca" => 779.67, "uk" => 827.25, "eu" => 830.73, "au" => 765.62 },
    # Xbox's estimated retail price: US$599.99, C$799.99, £499, €599, A$999, ₹69,990.
    # Sold in India, unlike the Steam Deck and Switch 2.
    "rogally" => { "us" => 599.99, "ca" => 552.46, "uk" => 636.05, "eu" => 638.77, "au" => 637.91, "in" => 758.63 }
  }.freeze

  # The two we promised, as they come: 12 hours, and 20 in India, where shipping costs most (agreed with Kartikey,
  # Dec 15, 2026, close to their delivered price at Shop::RATE). The same in every other region, so the promise is
  # one number.
  PRIZE_HOURS = { "in" => 20 }.freeze
  PRIZE_HOURS_DEFAULT = 12
  # On sale: a region's store selling it below its price in DELIVERED, for now, in US dollars like DELIVERED. The
  # shop prices it at the sale (price_for), shows what it was beside it and flags it limited time (ShopHelper#shop_sale).
  # Orders keep the hours they were bought at, so take a sale out when it ends and nothing bought changes.
  SALES = {
    # ASUS India, Dec 16, 2026: ₹59,990 (M.R.P. ₹83,990; Xbox's price ₹69,990), at Wise's rate. No end date given.
    "rogally" => { "in" => 650.24 }
  }.freeze

  # Choices that cost more together than apart, in US dollars: an Epic card starts at $15 (Fortnite gift cards come in
  # $15, $30, $50, $100 or $15 to $150), so a small Epic one is a $15 card, $5 (an hour) over a small Steam one.
  TOGETHER = {
    "giftcard" => { { "store" => "epic", "amount" => "10" } => 5 }
  }.freeze

  # From this many hours, a console's hours are rounded up to the next 5 (hours_for): 111 is 115. Under it they're as
  # priced, so the small ones, the Pocket and the two we promised keep their exact hours.
  ROUND_UP_FROM = 60

  def initialize(id:, maker:, name:, short:, kind:, screen:, blurb:, image:, alt:, url:, colors:, price:, vendor:, options: [], prize: false)
    @id, @maker, @name, @short, @kind, @screen, @blurb, @image, @alt, @url = id, maker, name, short, kind, screen, blurb, image, alt, url
    @prize = prize
    @colors = colors.map { |color| Color.new(**color) }.freeze
    @price = price
    @vendor = Vendor.new(**vendor)
    @options = options.map { |option| Option.new(**option) }.freeze
    @delivered = DELIVERED.fetch(id).freeze
  end

  ANBERNIC = { name: "Anbernic's store", url: "https://anbernic.com" }.freeze
  MIYOO = { name: "Miyoo's store", url: "https://lomiyoo.com" }.freeze
  RETROID = { name: "Retroid's store", url: "https://www.goretroid.com" }.freeze
  POWKIDDY = { name: "Powkiddy's store", url: "https://www.powkiddy.com" }.freeze
  MODRETRO = { name: "ModRetro's store", url: "https://modretro.com" }.freeze
  ANALOGUE = { name: "Analogue's store", url: "https://www.analogue.co" }.freeze
  NINTENDO = { name: "Nintendo's store", url: "https://www.nintendo.com" }.freeze
  PLAYSTATION = { name: "PlayStation Direct", url: "https://direct.playstation.com" }.freeze
  VALVE = { name: "Steam", url: "https://store.steampowered.com" }.freeze
  # The ROG Xbox Ally is sold through retailers: Xbox's page has each region's price and where to buy it.
  XBOX = { name: "Xbox's retailers", url: "https://www.xbox.com" }.freeze
  # Anbernic sells the same card upgrades across its consoles (a second card, in the box with the one it comes with),
  # and a bag for each as its own $9.99 product.
  ANBERNIC_CARDS = { id: "storage", label: "SD Card",
                     choices: [ { id: "64", name: "64G" }, { id: "128", name: "64G+128G", price: 30 },
                                { id: "256", name: "64G+256G", price: 50 } ] }.freeze
  ANBERNIC_BAG = { id: "bag", label: "Bag", choices: [ { id: "no", name: "No bag" }, { id: "yes", name: "Protective bag", price: 9.99 } ] }.freeze
  # Retroid sells a $10 carrying case for some of its consoles, on its own.
  RETROID_CASE = { id: "bag", label: "Case", choices: [ { id: "no", name: "No case" }, { id: "yes", name: "Carrying Case", price: 10 } ] }.freeze
  # Miyoo sells each with a card or without; no bags.
  MIYOO_CARD = { id: "storage", label: "SD Card", default: "64",
                 choices: [ { id: "none", name: "No Card" }, { id: "64", name: "64GB", price: 5 } ] }.freeze

  # Each as its maker's own store sells it (url), colours and extras named as the store names them, at its prices,
  # and only what's in stock (from its China warehouse, the one that has stock).
  ALL = [
    new(id: "rg35xx", maker: "ANBERNIC", name: "RG35XX Pro", short: "RG35XX", kind: "handheld", screen: "3.5″",
        blurb: "Horizontal, with two sticks and a 3.5-inch screen. Comfortable for long sits.",
        image: "rewards/rg35xx-pro.webp", alt: "ANBERNIC RG35XX Pro handheld in transparent teal",
        url: "https://anbernic.com/products/rg35xxpro",
        colors: [ { id: "teal", name: "Transparent Teal", hex: "#2bb5a8", clear: true }, { id: "white", name: "White", hex: "#f2f2f0" },
                  { id: "black", name: "Black", hex: "#2a2a2a" } ],
        price: 51.99, vendor: ANBERNIC, options: [ ANBERNIC_CARDS, ANBERNIC_BAG ], prize: true),
    new(id: "miyoo", maker: "Miyoo", name: "Mini Plus", short: "Miyoo", kind: "handheld", screen: "3.5″",
        blurb: "Vertical and pocket-sized, with a 3.5-inch screen. The one that fits in jeans.",
        image: "rewards/miyoo-mini-plus.webp", alt: "Miyoo Mini Plus handheld in gray, front and back",
        url: "https://lomiyoo.com/products/miyoo-mini-plus",
        colors: [ { id: "grey", name: "Gray", hex: "#9a9a9a" }, { id: "white", name: "White", hex: "#f2f2f0" },
                  { id: "black", name: "Black", hex: "#3a3a3a", clear: true }, { id: "purple", name: "Purple", hex: "#8a5cc9", clear: true } ],
        price: 54.99, vendor: MIYOO, options: [ MIYOO_CARD ], prize: true),
    new(id: "rg35xxsp", maker: "ANBERNIC", name: "RG35XX SP", short: "RG35XX SP", kind: "clamshell", screen: "3.5″",
        blurb: "A clamshell the shape of a GBA SP. Shut it and it sleeps, open it and you're back in.",
        image: "rewards/rg35xx-sp.webp", alt: "ANBERNIC RG35XX SP clamshell in silver, open",
        url: "https://anbernic.com/products/rg35xxsp",
        colors: [ { id: "silver", name: "Silver", hex: "#c9cbce" }, { id: "grey", name: "Gray", hex: "#8f9094" },
                  { id: "black", name: "Black Transparent", hex: "#353535", clear: true },
                  { id: "green", name: "Green Transparent", hex: "#4caf50", clear: true } ],
        price: 54.99, vendor: ANBERNIC,
        options: [ ANBERNIC_CARDS, ANBERNIC_BAG.merge(choices: [ { id: "no", name: "No bag" }, { id: "yes", name: "Leather bag", price: 9.99 } ]) ]),
    new(id: "rg34xxsp", maker: "ANBERNIC", name: "RG34XX SP", short: "RG34XX SP", kind: "clamshell", screen: "3.4″",
        blurb: "The SP shape with a wider 3:2 screen, so Game Boy Advance games fill it edge to edge.",
        image: "rewards/rg34xx-sp.webp", alt: "ANBERNIC RG34XX SP clamshell in yellow, open",
        url: "https://anbernic.com/products/rg34xxsp",
        colors: [ { id: "yellow", name: "Yellow", hex: "#f3c320" }, { id: "grey", name: "Gray", hex: "#8f9094" },
                  { id: "black", name: "Black", hex: "#2a2a2a" }, { id: "indigo", name: "Indigo", hex: "#3f3d8f" },
                  { id: "blue", name: "Metallic Blue", hex: "#3a6fb0" } ],
        price: 64.99, vendor: ANBERNIC, options: [ ANBERNIC_CARDS, ANBERNIC_BAG ]),
    new(id: "miyooflip", maker: "Miyoo", name: "Mini Flip", short: "Miyoo Flip", kind: "clamshell", screen: "2.8″",
        blurb: "The Mini, folded in half. A 2.8-inch screen you'll forget is in your pocket.",
        image: "rewards/miyoo-mini-flip.webp", alt: "Miyoo Mini Flip clamshell in pink, open",
        url: "https://lomiyoo.com/products/miyoo-mini-flip",
        colors: [ { id: "pink", name: "Pink", hex: "#f2b8c0" }, { id: "grey", name: "Gray", hex: "#a9a9a9" },
                  { id: "white", name: "White", hex: "#f2f2f0" }, { id: "black", name: "Black", hex: "#2a2a2a" },
                  { id: "yellow", name: "Yellow", hex: "#f5c84b" } ],
        price: 49.99, vendor: MIYOO, options: [ MIYOO_CARD ]),
    new(id: "rg28xx", maker: "ANBERNIC", name: "RG28XX", short: "RG28XX", kind: "handheld", screen: "2.8″",
        blurb: "Tiny: a 2.8-inch screen in a horizontal shell, not much bigger than a credit card.",
        image: "rewards/rg28xx.webp", alt: "ANBERNIC RG28XX handheld in beige white",
        url: "https://anbernic.com/products/rg28xx",
        colors: [ { id: "beige", name: "Beige White", hex: "#e9e1cf" }, { id: "black", name: "Black Transparent", hex: "#353535", clear: true } ],
        price: 36.99, vendor: ANBERNIC,
        options: [ { id: "storage", label: "SD Card",
                     choices: [ { id: "32", name: "32G" }, { id: "128", name: "32G+128G", price: 30 }, { id: "256", name: "32G+256G", price: 50 } ] },
                   ANBERNIC_BAG ]),
    new(id: "rgdsplus", maker: "ANBERNIC", name: "RG DS Plus", short: "RG DS Plus", kind: "clamshell", screen: "4.3″",
        blurb: "Two 4.3-inch screens in a clamshell, the bottom one a touchscreen with a stylus, like a DS.",
        image: "rewards/anbernic-rg-ds-plus.webp", alt: "ANBERNIC RG DS Plus clamshell in metallic blue, open",
        url: "https://anbernic.com/products/rg-ds-plus",
        colors: [ { id: "blue", name: "Metallic Blue", hex: "#3a3f8f" }, { id: "black", name: "Matte Black", hex: "#2a2a2a" },
                  { id: "pink", name: "Coral Pink", hex: "#f2a7a0" } ],
        price: 94.99, vendor: ANBERNIC,
        options: [ { id: "storage", label: "SD Card",
                     choices: [ { id: "16", name: "16G" }, { id: "64", name: "16G+64G", price: 15 }, { id: "128", name: "16G+128G", price: 30 } ] },
                   ANBERNIC_BAG ]),
    new(id: "v90s", maker: "Powkiddy", name: "V90S", short: "V90S", kind: "clamshell", screen: "3.5″",
        blurb: "A clamshell for not much: shut it like a GBA SP, with two card slots inside.",
        image: "rewards/powkiddy-v90s.webp", alt: "Powkiddy V90S clamshell in transparent black, open",
        url: "https://www.powkiddy.com/products/pre-sale-powkiddy-v90s-handheld-game-console",
        colors: [ { id: "black", name: "Transparent Black", hex: "#353535", clear: true }, { id: "yellow", name: "YELLOW", hex: "#f5c84b" },
                  { id: "red", name: "RED", hex: "#d8453d" }, { id: "grey", name: "Grey", hex: "#8f9094" } ],
        price: 49.99, vendor: POWKIDDY,
        options: [ { id: "bag", label: "Bag", choices: [ { id: "no", name: "No bag" }, { id: "yes", name: "Case Storage Bag", price: 8.99 } ] } ]),
    new(id: "rpclassic", maker: "Retroid", name: "Pocket Classic", short: "Pocket Classic", kind: "handheld", screen: "3.92″",
        blurb: "Shaped like a Game Boy, with an OLED screen and a fan, so it stays cool for the long ones.",
        image: "rewards/retroid-pocket-classic.webp", alt: "Retroid Pocket Classic handheld in Classic 6 grey",
        url: "https://www.goretroid.com/products/retroid-pocket-classic",
        colors: [ { id: "classic6", name: "Classic 6", hex: "#d9d6cf" }, { id: "classic6sg", name: "Classic 6 SG", hex: "#bdbab3" },
                  { id: "yellow", name: "PKM Yellow", hex: "#f5d33b" }, { id: "retro", name: "Retro", hex: "#b3ab98" } ],
        price: 99.00, vendor: RETROID),
    new(id: "chromatic", maker: "ModRetro", name: "Chromatic", short: "Chromatic", kind: "handheld", screen: "2.56″",
        blurb: "Plays real Game Boy and Game Boy Color cartridges, and comes with Tetris. Runs on AA batteries.",
        image: "rewards/modretro-chromatic.webp", alt: "ModRetro Chromatic handheld in transparent smoke, playing Tetris",
        url: "https://modretro.com/products/chromatic-transparent",
        colors: [ { id: "smoke", name: "Smoke", hex: "#4a4a4a", clear: true }, { id: "purple", name: "Purple", hex: "#8a5cc9", clear: true },
                  { id: "green", name: "Green", hex: "#4caf50", clear: true }, { id: "red", name: "Red", hex: "#d8453d", clear: true } ],
        price: 149.99, vendor: MODRETRO,
        options: [ { id: "power", label: "Power", choices: [ { id: "aa", name: "AA batteries" }, { id: "core", name: "Rechargeable Power Core", price: 34.99 } ] },
                   { id: "bag", label: "Case", choices: [ { id: "no", name: "No case" }, { id: "yes", name: "Chromatic Case", price: 29.99 } ] } ]),
    new(id: "rpduolite", maker: "Retroid", name: "Pocket Duo Lite", short: "Duo Lite", kind: "clamshell", screen: "5.5″",
        blurb: "Two screens in a clamshell, the way a DS does it: a 5.5-inch one up top and a 4.2-inch one below.",
        image: "rewards/retroid-pocket-duo-lite.webp", alt: "Retroid Pocket Duo Lite clamshell in black, open",
        url: "https://www.goretroid.com/products/retroid-pocket-duo-lite-handheld",
        colors: [ { id: "black", name: "Black", hex: "#2a2a2a" }, { id: "gc", name: "GC", hex: "#5b5bc4" },
                  { id: "16bit", name: "16Bit", hex: "#cfccc5" }, { id: "iceblue", name: "Ice Blue", hex: "#a9d4ec" },
                  { id: "purple", name: "Clear Purple", hex: "#8a5cc9", clear: true } ],
        price: 149.00, vendor: RETROID,
        options: [ { id: "model", label: "Model", choices: [ { id: "lite4", name: "Lite 4+64" }, { id: "lite6", name: "Lite 6+128", price: 20 },
                                                             { id: "plus8", name: "Plus 8+128", price: 70 } ] } ]),
    new(id: "rp5", maker: "Retroid", name: "Pocket 5", short: "Pocket 5", kind: "handheld", screen: "5.5″",
        blurb: "A big 5.5-inch OLED and enough power for PS2 and GameCube, not just the old 8-bit stuff.",
        image: "rewards/retroid-pocket-5.webp", alt: "Retroid Pocket 5 handheld in GC purple",
        url: "https://www.goretroid.com/products/retroid-pocket-5-handheld",
        colors: [ { id: "gc", name: "GC", hex: "#5b5bc4" }, { id: "16bit", name: "16Bit", hex: "#cfccc5" }, { id: "black", name: "Black", hex: "#2a2a2a" },
                  { id: "yellow", name: "Yellow", hex: "#f5d33b" }, { id: "turquoise", name: "Turquoise", hex: "#3fb8b0" } ],
        price: 179.00, vendor: RETROID, options: [ RETROID_CASE ]),
    new(id: "rpflip2", maker: "Retroid", name: "Pocket Flip 2", short: "Flip 2", kind: "clamshell", screen: "5.5″",
        blurb: "The Pocket 5's power folded into a clamshell, with a 5.5-inch OLED that flips up.",
        image: "rewards/retroid-pocket-flip-2.webp", alt: "Retroid Pocket Flip 2 clamshell in black, open",
        url: "https://www.goretroid.com/products/retroid-pocket-flip-2",
        colors: [ { id: "black", name: "Black", hex: "#2a2a2a" }, { id: "gc", name: "GC", hex: "#5b5bc4" } ],
        price: 189.00, vendor: RETROID, options: [ RETROID_CASE ]),
    # The holiday round's shelf, past the handhelds (PagesHelper#hero_prizes): a gift card for the smallest games, up
    # to what a game that goes viral gets. Priced like everything else: its hours are its price in hours (Shop).
    new(id: "giftcard", maker: "Steam, Epic or Nintendo", name: "gift card", short: "Gift card", kind: "gift_card", screen: nil,
        blurb: "A digital gift card for Steam, the Epic Games Store or the Nintendo eShop, sent to your email. Spend it on any game.",
        image: "prizes/steam-logo.webp", alt: "The Steam logo",
        url: "https://store.steampowered.com/digitalgiftcards/",
        colors: [ { id: "digital", name: "Digital", hex: "#1b2838" } ],
        price: 10.00, vendor: VALVE,
        # Each store is bought from somewhere of its own: Steam's from Steam, Epic's (Fortnite gift cards, for the Epic
        # Games Store) and Nintendo's through retailers. No GOG: it sells no gift cards, only games given as gifts.
        options: [ { id: "store", label: "Store", choices: [
                     { id: "steam", name: "Steam" },
                     { id: "epic", name: "Epic Games", seller: { name: "Epic's retailers", url: "https://www.epicgames.com/redeem" },
                       note: "heads up: epic cards are fortnite gift cards, and they only redeem on an epic account that pays in US dollars. " \
                             "check yours before you buy. epic doesn't sell cards as small as steam's, so a small one takes an hour more." },
                     { id: "nintendo", name: "Nintendo eShop", seller: { name: "Nintendo's retailers", url: "https://www.nintendo.com/us/giftcards/" } } ] },
                   # The amount is its id in dollars, for whoever orders it; the shop only ever shows hours.
                   { id: "amount", label: "Size", choices: [ { id: "10", name: "Small" }, { id: "25", name: "Medium", price: 15 },
                                                             { id: "50", name: "Large", price: 40 }, { id: "100", name: "Extra large", price: 90 } ] } ]),
    new(id: "pocket", maker: "Analogue", name: "Pocket", short: "Pocket", kind: "handheld", screen: "3.5″",
        blurb: "Plays real Game Boy, Color and Advance cartridges on a sharp 3.5-inch screen, and has a synth built in.",
        image: "prizes/analogue-pocket.webp", alt: "Analogue Pocket handheld in black",
        url: "https://www.analogue.co/pocket",
        colors: [ { id: "black", name: "Black", hex: "#2a2a2a" }, { id: "white", name: "White", hex: "#f2f2f0" } ],
        price: 239.99, vendor: ANALOGUE),
    new(id: "switch2", maker: "Nintendo", name: "Switch 2", short: "Switch 2", kind: "console", screen: "7.9″",
        blurb: "Nintendo's new one: a 7.9-inch screen in your hands, or on the TV in its dock.",
        image: "prizes/switch-2.webp", alt: "Nintendo Switch 2 with its Joy-Con attached",
        url: "https://www.nintendo.com/us/gaming-systems/switch-2/",
        colors: [ { id: "black", name: "Black", hex: "#2a2a2a" } ],
        price: 499.99, vendor: NINTENDO),
    new(id: "ps5", maker: "Sony", name: "PS5", short: "PS5", kind: "console", screen: nil,
        blurb: "The PlayStation 5, with its disc drive and a DualSense controller.",
        image: "prizes/ps5.webp", alt: "PlayStation 5 console standing beside its controller",
        url: "https://direct.playstation.com/en-us/buy-consoles/playstation5-console",
        colors: [ { id: "white", name: "White", hex: "#f2f2f0" } ],
        price: 649.99, vendor: PLAYSTATION),
    new(id: "steamdeck", maker: "Valve", name: "Steam Deck OLED", short: "Steam Deck", kind: "handheld", screen: "7.4″",
        blurb: "A whole gaming PC in your hands, with a 7.4-inch OLED screen and your Steam library on it.",
        image: "prizes/steam-deck.webp", alt: "Valve Steam Deck OLED handheld",
        url: "https://store.steampowered.com/steamdeck",
        colors: [ { id: "black", name: "Black", hex: "#2a2a2a" } ],
        price: 789.00, vendor: VALVE,
        options: [ { id: "storage", label: "Storage", choices: [ { id: "512", name: "512GB" }, { id: "1tb", name: "1TB", price: 160 } ] } ]),
    # The Ally X is the upgrade: 24GB and 1TB for $400 more, what it costs over the Ally in the US. It only comes in
    # black (the Ally only in white), which its choice says, so whoever orders it knows.
    new(id: "rogally", maker: "ASUS", name: "ROG Xbox Ally", short: "ROG Ally", kind: "handheld", screen: "7″",
        blurb: "An Xbox you can take anywhere: a Windows handheld with Xbox grips and buttons, and Game Pass and your Steam games on it.",
        image: "prizes/rog-xbox-ally.webp", alt: "ASUS ROG Xbox Ally handheld in white",
        url: "https://www.xbox.com/en-US/handhelds/rog-xbox-ally",
        colors: [ { id: "white", name: "White", hex: "#f2f2f0" } ],
        price: 599.99, vendor: XBOX,
        options: [ { id: "model", label: "Model", choices: [ { id: "ally", name: "Ally: 16GB, 512GB" },
                                                             { id: "allyx", name: "Ally X upgrade: black, 24GB, 1TB", price: 400 } ] } ])
  ].freeze

  def self.ids = ALL.map(&:id)

  # The two we promised, at PRIZE_HOURS.
  def self.prizes = ALL.select(&:prize?)

  # The two prizes first, then the rest by the hours they take (Shop): the shop's shelf, and onboarding's first few.
  def self.by_hours(region = Region::DEFAULT)
    ALL.each_with_index.sort_by { |console, order| [ console.prize? ? 0 : 1, console.hours_for({}, region), order ] }.map(&:first)
  end

  def self.find(id) = ALL.find { |console| console.id == id }

  # "ANBERNIC RG35XX Pro"
  def full = "#{maker} #{name}"

  def kind_label = KINDS.fetch(kind)

  def clamshell? = kind == "clamshell"

  def prize? = @prize

  # One of its colours by id, or nil.
  def color(id) = colors.find { |color| color.id == id }

  # The one you get if you don't say.
  def default_color = colors.first

  def option(id) = options.find { |option| option.id == id }

  # Every option on its default: { "storage" => "64", "bag" => "no" }.
  def default_choices = options.to_h { |option| [ option.id, option.default ] }

  # The choices made (option id => choice id), with the defaults for any not made. Unknown options and choices are
  # left out: see Project's validation for saying no to them.
  def choices_for(picked)
    picked = self.class.picks(picked)
    options.to_h do |option|
      id = picked[option.id].to_s
      [ option.id, option.choice(id) ? id : option.default ]
    end
  end

  # What's wrong with these choices, if anything: options it doesn't have, or choices an option doesn't offer.
  def unknown_choices(picked)
    self.class.picks(picked).reject { |option_id, choice_id| option(option_id.to_s)&.choice(choice_id.to_s) }.keys.map(&:to_s)
  end

  # Choices as a hash of strings, from a hash, nothing, or the JSON they're stored as (which is how they arrive from
  # a server that started before the column did).
  def self.picks(picked)
    picked = JSON.parse(picked) if picked.is_a?(String)
    picked.to_h.to_h { |option, choice| [ option.to_s, choice.to_s ] }
  rescue JSON::ParserError
    {}
  end

  def gift_card? = kind == "gift_card"

  # Its store ships it to that region (DELIVERED): if not, it isn't in the shop there, to pick or buy.
  def ships_to?(region = Region::DEFAULT) = @delivered.key?(region.to_s)

  # Sold out at its store (Rails.configuration.x.sold_out): it isn't in the shop anywhere until it's back.
  def sold_out? = Rails.configuration.x.sold_out.include?(id)

  # In the shop for that region, to pick or buy: in stock, and its store ships there.
  def available_in?(region = Region::DEFAULT) = !sold_out? && ships_to?(region)

  # Why it isn't, as a sentence to finish: "The Mini Plus is sold out right now", or "The Switch 2 doesn't ship to
  # India". Nil if it is.
  def unavailable_because(region = Region::DEFAULT)
    if sold_out? then "The #{name} is sold out right now"
    elsif !ships_to?(region) then "The #{name} doesn't ship to #{Region.name(region)}"
    end
  end

  # Its price with these choices (defaults for any not made), delivered to a region (DELIVERED), with its extras at
  # what its maker charges for them. Somewhere it doesn't ship, the United States' price, so it still shows hours.
  def price_for(picked = {}, region = Region::DEFAULT) = priced(picked, region, true)

  # What it'd cost without its sale (SALES): what the shop shows crossed out.
  def regular_price_for(picked = {}, region = Region::DEFAULT) = priced(picked, region, false)

  # Its sale price in a region (SALES), if it's on sale there.
  def sale_price(region) = SALES.dig(id, region.to_s)

  def on_sale?(region) = !sale_price(region).nil?

  # The hours it takes to afford, with these choices, in a region: its price in hours (Shop.hours_for). A prize is
  # PRIZE_HOURS as it comes (that's what we promised), and an extra on it adds what the extra costs, in hours (a
  # cheaper choice takes nothing off).
  def hours_for(picked = {}, region = Region::DEFAULT) = hours_priced(picked, region, true)

  # The hours without its sale (SALES): what the shop shows crossed out.
  def regular_hours_for(picked = {}, region = Region::DEFAULT) = hours_priced(picked, region, false)

  # 111 → 115, 120 → 120: up to the next 5, from ROUND_UP_FROM; 59 and under as they are (53 stays 53).
  def rounded(hours) = hours >= ROUND_UP_FROM ? (hours / 5.0).ceil * 5 : hours

  # Every way its options can be picked, and the hours each takes: { "bag=no|storage=64" => 12.0, ... }, keyed the
  # way shop_controller.js keys a pick, so the shop can total one without knowing what anything costs.
  def hours_table(region = Region::DEFAULT) = hours_table_priced(region, true)

  # hours_table without its sale (SALES).
  def regular_hours_table(region = Region::DEFAULT) = hours_table_priced(region, false)

  private

  # price_for, hours_for and hours_table, with or without a sale. (Positional, so a braceless hash of choices, as in
  # hours_for("amount" => "100"), is never read as keywords.)
  def priced(picked, region, sale)
    choices = choices_for(picked)
    extras = choices.sum { |option_id, choice_id| option(option_id).choice(choice_id).price } +
             TOGETHER.fetch(id, {}).sum { |together, price| together <= choices ? price : 0 }
    base = (sale && sale_price(region)) || @delivered[region.to_s] || @delivered.fetch(Region::DEFAULT)
    (base + extras).round(2)
  end

  def hours_priced(picked, region, sale)
    return rounded(Shop.hours_for(priced(picked, region, sale))) unless prize?

    rounded(PRIZE_HOURS.fetch(region.to_s, PRIZE_HOURS_DEFAULT) + Shop.hours_for([ priced(picked, region, sale) - priced({}, region, sale), 0 ].max))
  end

  def hours_table_priced(region, sale)
    combinations = options.reduce([ {} ]) do |picks, option|
      picks.flat_map { |picked| option.choices.map { |choice| picked.merge(option.id => choice.id) } }
    end
    combinations.to_h { |picked| [ self.class.choices_key(picked), hours_priced(picked, region, sale) ] }
  end

  public

  # "bag=no|storage=64": choices in one string, options in order.
  def self.choices_key(picked)
    picks(picked).sort.map { |option, choice| "#{option}=#{choice}" }.join("|")
  end

  # Who sells it with these choices, and the link to buy it there: its maker's store, unless a choice says otherwise
  # (a gift card's store).
  def seller_for(picked = {})
    choices_for(picked).filter_map { |option_id, choice_id| option(option_id).choice(choice_id).seller }.first || vendor
  end

  def url_for(picked = {})
    (chosen = seller_for(picked)) == vendor ? url : chosen.url
  end

  # "anbernic.com": where it's ordered from, for the formula bar.
  def site = URI(vendor.url).host

  # The extras that cost something, for a sentence: "128 GB card, with a bag".
  # A gift card as whoever orders it needs it: "$15 Epic Games gift card". Its price is its face value (DELIVERED, its
  # size and TOGETHER), so that's what to buy.
  def card_label(picked = {})
    store = option("store").choice(choices_for(picked)["store"]).name
    "$#{price_for(picked).round} #{store} gift card"
  end

  def extras_label(picked = {})
    choices_for(picked).filter_map { |option_id, choice_id| (choice = option(option_id).choice(choice_id)).price.positive? ? choice.name.downcase_first : nil }
                       .join(", ").presence
  end
end
