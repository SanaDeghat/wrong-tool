require "test_helper"

class ShopHelperTest < ActionView::TestCase
  test "columns are named the way a sheet names them, past Z too, and a tile covers three" do
    assert_equal %w[A Z AA AB AZ BA ZZ AAA], [ 0, 25, 26, 27, 51, 52, 701, 702 ].map { |index| column_name(index) }
    assert_equal %w[H I J], shop_tile_columns("H4")
    assert_equal %w[Z AA AB], shop_tile_columns("Z4")
    assert_equal %w[AI AJ AK], shop_tile_columns("AI4")
  end

  test "a gift card's sizes carry their dollars, for Clippy to say, and nothing else does" do
    card = Console.find("giftcard")
    amount = card.option("amount")
    assert_equal [ 10, 25, 50, 100 ], amount.choices.map { |choice| shop_card_usd(card, amount, choice) }
    assert_equal [ 2, 5, 10, 20 ], amount.choices.map { |choice| card.hours_for({ "amount" => choice.id }) }, "$5 an hour"
    store = card.option("store")
    assert_nil shop_card_usd(card, store, store.choices.first)
  end

  test "a sale shows where it's on sale, with what it was, and not to someone with another seller's hours" do
    ally = Console.find("rogally")
    sale = shop_sale(ally, "in")
    assert_equal 155, sale[:was].values.min
    assert_equal Region.name("in"), sale[:where]
    assert_nil shop_sale(ally, "us")
    assert_nil shop_sale(Console.find("ps5"), "in")
  end
end
