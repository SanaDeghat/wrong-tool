require "test_helper"

# Regional pricing: the same prize takes more hours where getting it there costs more (Region, Console#price_for).
class RegionTest < ActiveSupport::TestCase
  test "a country is its region, one we don't place is the rest of the world, and none is the United States" do
    assert_equal %w[us ca uk eu eu au in xx us us],
                 [ "US", "ca", "GB", "DE", "Germany", "AU", "IN", "BR", "", nil ].map { |country| Region.for_country(country) }
  end

  test "in the United States everything costs what it did" do
    Console::ALL.each do |console|
      assert_equal console.price_for, console.price_for({}, "us"), console.id
      assert_equal console.hours_for, console.hours_for({}, "us"), console.id
    end
  end

  test "shipping it further is more hours, extras included" do
    console = Console.find("rp5") # $179, case $10
    assert_equal [ 179.0, 223.75, 259.55 ], %w[us eu in].map { |region| console.price_for({}, region) }
    assert_equal [ 43, 54, 63 ], %w[us eu in].map { |region| console.hours_for({}, region) }
    assert_equal 236.25, console.price_for({ "bag" => "yes" }, "eu"), "the case takes the multiplier too"
    assert_equal console.hours_table("in").values.min, console.hours_for({}, "in")
  end

  test "a big console is what the shops there charge, where we know" do
    switch = Console.find("switch2")
    assert_equal [ 449.99, 504.99, 619.99 ], %w[us uk in].map { |region| switch.price_for({}, region) }
    assert_equal (449.99 * 1.3).round(2), switch.price_for({}, "xx"), "nowhere we know the price: the multiplier"

    deck = Console.find("steamdeck")
    assert_equal (609.99 + 100 * 1.22).round(2), deck.price_for({ "storage" => "1tb" }, "uk")
  end

  test "a gift card is the same everywhere, and the two we promised are 10 hours as they come" do
    card = Console.find("giftcard")
    assert_equal [ card.hours_for ], Region.ids.map { |region| card.hours_for({}, region) }.uniq

    Console.prizes.each do |console|
      assert_equal [ 10 ], Region.ids.map { |region| console.hours_for({}, region) }.uniq, console.id
    end
    miyoo = Console.find("miyoo")
    assert_operator miyoo.hours_for({ "storage" => "64" }, "in"), :>=, miyoo.hours_for({ "storage" => "64" }, "us")
  end

  test "yours is your address's country: what your pick takes, and what buying it spends" do
    user = users(:orpheus)
    user.update!(prize: "rp5", address: { "country" => "US" })
    assert_equal [ "us", 43 ], [ user.region, user.hours_needed ]

    user.update!(address: { "street_address" => "1 MG Road", "locality" => "Bengaluru", "country" => "IN" })
    assert_equal [ "in", 63, 259.55 ], [ user.region, user.hours_needed, user.prize_price ]

    user.update!(address: nil)
    assert_equal [ "us", 43 ], [ user.region, user.hours_needed ], "no address yet"
  end
end
