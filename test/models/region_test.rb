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
    assert_equal 995.47, deck.price_for({ "storage" => "1tb" }, "uk")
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

    ask = SellerRequest.new(user:, prize: "switch2", url: "https://example.com/switch2")
    assert_not ask.valid?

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
      assert_not SellerRequest.new(user:, prize: "miyoo", url: "https://example.com/miyoo").valid?
    end

    assert Console.find("miyoo").available_in?("us"), "back in stock"
  end

  test "the ROG Xbox Ally is each region's Xbox price, India included, with the Ally X as an upgrade" do
    ally = Console.find("rogally")
    assert_equal({ "us" => 120, "ca" => 111, "uk" => 128, "eu" => 129, "au" => 128, "in" => 152 },
                 Region.ids.select { |region| ally.ships_to?(region) }.to_h { |region| [ region, ally.hours_for({}, region) ] })
    assert_not ally.ships_to?("xx")
    assert_equal 200, ally.hours_for({ "model" => "allyx" }, "us"), "$400 more, at $5 an hour"
    assert_equal "ally X upgrade: black, 24GB, 1TB", ally.extras_label({ "model" => "allyx" })
    assert_nil ally.extras_label, "the Ally as it comes"
  end

  test "a gift card can be for the Nintendo eShop, the same price as the rest" do
    card = Console.find("giftcard")
    assert_equal "Nintendo eShop", card.option("store").choice("nintendo").name
    assert_equal card.hours_for({ "store" => "steam", "amount" => "25" }), card.hours_for({ "store" => "nintendo", "amount" => "25" })
  end
end
