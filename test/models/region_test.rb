require "test_helper"

# Regional pricing: the same prize takes the hours it costs to get it there (Console::DELIVERED), and isn't in the shop
# where its store won't ship (Console#ships_to?).
class RegionTest < ActiveSupport::TestCase
  test "a country is its region, one we don't place is the rest of the world, and none is the United States" do
    assert_equal %w[us ca uk eu eu au in xx us us],
                 [ "US", "ca", "GB", "DE", "Germany", "AU", "IN", "BR", "", nil ].map { |country| Region.for_country(country) }
  end

  test "every console ships to the United States, and has a delivered price for each region it ships to" do
    Console::ALL.each do |console|
      assert console.ships_to?("us"), console.id
      assert_equal console.price_for, console.price_for({}, "us"), console.id
      assert_equal (Console::DELIVERED.fetch(console.id).keys - Region.ids), [], console.id
    end
    assert_equal Console.ids.sort, Console::DELIVERED.keys.sort
  end

  test "what it costs delivered, in hours, extras at the maker's price" do
    console = Console.find("rp5") # $179, case $10
    assert_equal [ 205.0, 204.0, 197.0 ], %w[us eu in].map { |region| console.price_for({}, region) }
    assert_equal [ 41, 41, 40 ], %w[us eu in].map { |region| console.hours_for({}, region) }
    assert_equal 214.0, console.price_for({ "bag" => "yes" }, "eu")
    assert_equal console.hours_table("in").values.min, console.hours_for({}, "in")

    deck = Console.find("steamdeck")
    assert_equal 987.25, deck.price_for({ "storage" => "1tb" }, "uk")
  end

  test "where its store won't ship, it isn't in the shop, but still shows the US hours" do
    switch = Console.find("switch2")
    assert_equal [ true, true, false, false ], %w[us uk in xx].map { |region| switch.ships_to?(region) }
    assert_equal switch.price_for, switch.price_for({}, "in")
    assert_equal %w[us], Region.ids.select { |region| Console.find("rg35xxsp").ships_to?(region) }
    assert_not Console.find("chromatic").ships_to?("in")
  end

  test "a gift card is the same everywhere, and the two we promised are 12 hours as they come, 20 in India" do
    card = Console.find("giftcard")
    assert_equal [ 2 ], Region.ids.map { |region| card.hours_for({}, region) }.uniq
    assert_equal 20, card.hours_for({ "amount" => "100" }, "in")

    Console.prizes.each do |console|
      assert_equal({ "in" => 20 }, Region.ids.to_h { |region| [ region, console.hours_for({}, region) ] }.reject { |_, hours| hours == 12 }, console.id)
      assert Region.ids.all? { |region| console.ships_to?(region) }, "#{console.id} ships everywhere"
    end
    assert_equal 26, Console.find("rg35xx").hours_for({ "storage" => "128" }, "in"), "an extra is its price in hours"
  end

  test "yours is your address's country: what your pick takes, and what buying it spends" do
    user = users(:orpheus)
    user.update!(prize: "rp5", address: { "country" => "US" })
    assert_equal [ "us", 41 ], [ user.region, user.hours_needed ]

    user.update!(address: { "street_address" => "1 MG Road", "locality" => "Bengaluru", "country" => "IN" })
    assert_equal [ "in", 40, 197.0 ], [ user.region, user.hours_needed, user.prize_price ]

    user.update!(address: nil)
    assert_equal [ "us", 41 ], [ user.region, user.hours_needed ], "no address yet"
  end

  test "you can't pick or buy one that doesn't ship to you, but a pick from before stays yours to look at" do
    user = users(:orpheus)
    user.update!(address: { "street_address" => "1 MG Road", "locality" => "Bengaluru", "country" => "IN" })

    user.prize = "switch2"
    assert_not user.valid?
    assert_equal [ "The Switch 2 doesn't ship to India, so it isn't in the shop for you" ], user.errors.full_messages
    assert_not user.ships_here?(Console.find("switch2"))

    user.reload.update_columns(prize: "switch2")
    assert user.reload.valid?, "nothing to say about a pick that isn't changing"
    assert_not user.claimable?
    order = Order.new(user:, prize: "switch2")
    assert_not order.valid?
    assert_equal "The Switch 2 doesn't ship to India, so it can't be bought there.", order.problem

    ask = SellerRequest.create!(user:, prize: "switch2", url: "https://example.com/switch2")
    assert_not user.can_get?(Console.find("switch2")), "asked isn't approved"
    ask.decide!("approved", by: users(:ana), hours: 110)
    ask.respond!(true)
    user = User.find(user.id)
    assert user.can_get?(Console.find("switch2")), "another seller that ships to India: it's in their shop"
    assert_equal 110, user.hours_for(Console.find("switch2"))
    user.prize = "switch2"
    assert user.valid?
    user.reload

    user.pledging = true
    user.prize = "steamdeck"
    assert user.valid?, "onboarding's pledge is a goal: it's let through"
  end

  test "a sold-out console is in no one's shop: a pick from before stays, but nobody picks or buys one till it's back" do
    user = users(:orpheus)
    with_sold_out("miyoo") do
      miyoo = Console.find("miyoo")
      assert miyoo.sold_out?
      assert_equal [ false ], Region.ids.map { |region| miyoo.available_in?(region) }.uniq
      assert_equal "The Mini Plus is sold out right now", miyoo.unavailable_because("in")
      assert_nil Console.find("rg35xx").unavailable_because

      assert_equal "miyoo", user.prize
      assert user.valid?, "their pick stays theirs"
      assert_not user.claimable?
      user.prize = "rg35xx"
      user.save!
      user.prize = "miyoo"
      assert_not user.valid?
      assert_equal [ "The Mini Plus is sold out right now, so it isn't in the shop for you" ], user.errors.full_messages

      order = Order.new(user: user.reload, prize: "miyoo")
      assert_not order.valid?
      assert_equal "The Mini Plus is sold out right now, so it can't be bought.", order.problem
      assert SellerRequest.new(user:, prize: "miyoo", url: "https://example.com/miyoo").valid?, "another seller might have it"
    end

    assert Console.find("miyoo").available_in?("us"), "back in stock"
  end

  test "the ROG Xbox Ally is each region's Xbox price, India included, with the Ally X as an upgrade" do
    ally = Console.find("rogally")
    assert_equal({ "us" => 120, "ca" => 115, "uk" => 130, "eu" => 130, "au" => 130, "in" => 135 },
                 Region.ids.select { |region| ally.ships_to?(region) }.to_h { |region| [ region, ally.hours_for({}, region) ] })
    assert_not ally.ships_to?("xx")
    assert_equal 200, ally.hours_for({ "model" => "allyx" }, "us"), "$400 more, at $5 an hour"
    assert_equal "ally X upgrade: black, 24GB, 1TB", ally.extras_label({ "model" => "allyx" })
    assert_nil ally.extras_label, "the Ally as it comes"
  end

  test "from 60 hours, hours are rounded up to the next 5, everywhere and with every upgrade; under, as priced" do
    Console::ALL.each do |console|
      Region.ids.select { |region| console.ships_to?(region) }.each do |region|
        console.hours_table(region).each do |key, hours|
          assert_equal 0, hours % 5, "#{console.id} #{key} in #{region}: #{hours}" if hours >= Console::ROUND_UP_FROM
        end
      end
    end
    assert_equal [ 95, 115, 160 ], %w[switch2 ps5 steamdeck].map { |id| Console.find(id).hours_for({}, "ca") }
    assert_equal 53, Console.find("pocket").hours_for, "under 60: as priced"
    assert_equal 58, Console.find("pocket").hours_for({}, "uk"), "under 60: as priced"
  end

  test "on sale, it's the sale price where it's on sale, and only there; without the sale, what it was" do
    ally = Console.find("rogally")
    assert ally.on_sale?("in")
    assert_not ally.on_sale?("us")
    assert_equal 135, ally.hours_for({}, "in"), "₹59,990 at ASUS India"
    assert_equal 155, ally.regular_hours_for({}, "in"), "₹69,990, Xbox's price"
    assert_equal 120, ally.regular_hours_for({}, "us")
    assert_equal ally.regular_hours_for({ "model" => "allyx" }, "in") - 80, ally.regular_hours_for({}, "in")
  end

  test "a small Epic card is $15, the smallest Epic sells: an hour more than a small Steam one; the rest the same" do
    card = Console.find("giftcard")
    assert_equal [ 2, 3, 2 ], %w[steam epic nintendo].map { |store| card.hours_for({ "store" => store, "amount" => "10" }) }
    assert_equal [ 5, 5, 5 ], %w[steam epic nintendo].map { |store| card.hours_for({ "store" => store, "amount" => "25" }) }
    assert_equal "$15 Epic Games gift card", card.card_label({ "store" => "epic", "amount" => "10" })
    assert_equal "$100 Steam gift card", card.card_label({ "amount" => "100" })
    assert_match "US dollars", card.option("store").choice("epic").note
    assert_no_match(/\$\d/, card.option("store").choice("epic").note, "the shop's data is hours, never prices")
  end

  test "a gift card can be for the Nintendo eShop, the same price as the rest" do
    card = Console.find("giftcard")
    assert_equal "Nintendo eShop", card.option("store").choice("nintendo").name
    assert_equal card.hours_for({ "store" => "steam", "amount" => "25" }), card.hours_for({ "store" => "nintendo", "amount" => "25" })
  end

  test "a gift card is bought from its store's own seller, and the order goes there" do
    card = Console.find("giftcard")
    assert_equal [ "Steam", "https://store.steampowered.com/digitalgiftcards/" ], [ card.seller_for.name, card.url_for ]
    assert_equal [ "Steam", "Epic's retailers", "Nintendo's retailers" ],
                 %w[steam epic nintendo].map { |store| card.seller_for("store" => store).name }
    assert_nil card.option("store").choice("gog"), "GOG sells no gift cards"
    assert_equal "https://www.nintendo.com/us/giftcards/", card.url_for("store" => "nintendo")
    assert_equal Console.find("rg35xx").vendor, Console.find("rg35xx").seller_for("storage" => "128"), "a handheld's extras come from its maker"

    user = users(:orpheus)
    order = Order.new(user:, prize: "giftcard", prize_options: { store: "nintendo", amount: "25" })
    order.valid?
    assert_equal [ "https://www.nintendo.com/us/giftcards/", "Nintendo's retailers" ], [ order.seller_url, order.seller_name ]
  end
end
