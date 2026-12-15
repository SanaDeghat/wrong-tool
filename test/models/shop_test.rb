require "test_helper"

class ShopTest < ActiveSupport::TestCase
  test "hours are what it costs delivered, $5 an hour, always rounded up to a whole one" do
    assert_equal 0, Shop.hours_for(0)
    assert_equal 8, Shop.hours_for(36.99)
    assert_equal 10, Shop.hours_for(50)
    assert_equal 12, Shop.hours_for(57.99)
    assert_equal 18, Shop.hours_for(90)
    assert_equal 11, Shop.hours_for(50.01)
    assert_equal 10, Shop.hours_for(50 + 0.0000001), "a hair over, from floating point, isn't an hour over"
    assert Shop.hours_for(57.99).integer?
    Console::ALL.reject(&:prize?).each do |console|
      Region.ids.select { |region| console.ships_to?(region) }.each do |region|
        assert_operator Shop.hours_for(console.price_for({}, region)) * Shop::RATE, :>=, console.price_for({}, region), "#{console.id} in #{region}"
      end
    end
  end
end
