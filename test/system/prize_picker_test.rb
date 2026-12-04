require "application_system_test_case"

class PrizePickerTest < ApplicationSystemTestCase
  test "your first game sits beside the pitch, and the tiers past it are named, in order" do
    visit root_path

    within ".hero__first" do
      assert_text "Tier 1 · Play to the end"
      assert_text "A snail with places to be."
      assert_text "Made in desmos by a teen Hack Clubber. Someone can play it to the end."
      assert_text "A game this size gets you a gift card."
    end
    assert_equal [ "Tier 2Win or lose", "Tier 3Play it twice", "Tier 4More to find", "Tier 5Keep playing", "Tier 6Strangers play it" ], all(".hero__tier").map { |tier| tier.text.delete("\n") }
    assert_equal [ "RG35XX Pro", "Pocket Classic", "Chromatic", "Analogue Pocket", "Switch 2", "PS5", "Steam Deck" ], all(".hero__prizes .hero__pick-name").map(&:text)
    assert_equal [ "3 players", "5 players", "10 players", "15 players", "25+ strangers", "25+ strangers", "25+ strangers" ], all(".hero__prizes .hero__pick-goal").map(&:text)
    assert_text "keep building. every tier up is a bigger prize"
    assert_no_selector ".flap"
  end

  test "it walks from your first game along the tiers by itself" do
    visit root_path

    assert_selector ".hero__first[aria-pressed=true]"
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 1 · Gift cards"
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "RG35XX Pro", wait: 5
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 2 · RG35XX Pro"
    assert_selector ".hero__pick-detail.is-picked", text: "You can win it or lose it."
    assert_selector ".hero__pick-detail.is-picked", text: "like Lunar Lander, made in Desmos"
  end

  test "picking a prize says what its tier wants, and stays there" do
    visit root_path

    find(".hero__pick-prize", text: "PS5").click
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 6 · PS5"
    assert_selector ".hero__pick-detail.is-picked", text: "People you've never met play it."
    assert_selector ".hero__pick-detail.is-picked", text: "like Celeste, made in a browser tab"
    assert_equal "PRIZE(\"PS5\")", find(".hero__pick-shelf")["data-formula"].delete_prefix("=")

    find("body").hover # not resting on the shelf, so only the pick holds it
    sleep 4
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "PS5"

    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 6 · Steam Deck"
    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__first[aria-pressed=true]"
    find("button[aria-label='Smaller prize']").click
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "Steam Deck"
  end
end
