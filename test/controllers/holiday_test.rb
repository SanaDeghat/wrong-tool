require "test_helper"

# The holiday layer: on by itself from Dec 1 to New Year's Day, with snow you can turn off (and that stays off).
class HolidayTest < ActionDispatch::IntegrationTest
  test "in December the page wears the holiday layer, and it snows" do
    travel_to Time.utc(2026, 12, 7, 12) do
      get root_path
      assert_select "body.holiday:not(.holiday--no-snow)[data-controller=holiday]"
      assert_select ".holiday-snow[aria-hidden=true] i", count: 36
      assert_select ".holiday-snow-toggle[aria-pressed=true][data-action='holiday#toggleSnow']", text: "Snow"
    end
  end

  test "snow turned off stays off, and the rest of the layer stays" do
    travel_to Time.utc(2027, 1, 1, 12) do
      cookies[:snow] = "off"
      get root_path
      assert_select "body.holiday.holiday--no-snow"
      assert_select ".holiday-snow-toggle[aria-pressed=false]"
    end
  end

  test "after New Year's Day it's the app as it always looks" do
    travel_to Time.utc(2027, 1, 2, 12) do
      get root_path
      assert_select "body.holiday", count: 0
      assert_select ".holiday-snow, .holiday-snow-toggle", count: 0
    end
  end
end
