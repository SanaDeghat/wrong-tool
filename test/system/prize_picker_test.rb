require "application_system_test_case"

class PrizePickerTest < ApplicationSystemTestCase
  test "the shelf walks along the prizes by itself" do
    visit root_path

    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "gift cards & grants"
    assert_selector ".hero__pick-detail.is-picked", text: "2 minutes of play"
    assert_selector ".hero__pick-detail.is-picked .hero__pick-start", text: "start here"
    # The smallest prize, where newcomers start, stays up three times as long as the rest.
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "RG35XX Pro", wait: 12
    assert_selector ".hero__pick-detail.is-picked", text: "5 minutes of play"
  end

  test "picking a prize says what a game needs for it, and stays there" do
    visit root_path

    find(".hero__pick-prize", text: "PS5").click
    assert_selector ".hero__pick-detail.is-picked", text: "500 players"
    assert_selector ".hero__pick-detail.is-picked", text: "like Celeste, in a browser tab · went viral · by a teen Hack Clubber"
    assert_equal "PRIZE(\"PS5\")", find(".hero__pick-shelf")["data-formula"].delete_prefix("=")

    find("body").hover # not resting on the shelf, so only the pick holds it
    sleep 4
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "PS5"

    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__pick-detail.is-picked", text: "1,000+ players"
    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__pick-detail.is-picked", text: "2 minutes of play"
    find("button[aria-label='Smaller prize']").click
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "Steam Deck"
  end
end
