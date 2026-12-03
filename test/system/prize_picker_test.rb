require "application_system_test_case"

class PrizePickerTest < ApplicationSystemTestCase
  test "your first game sits beside the pitch, and the tiers past it are named, in order" do
    visit root_path

    within ".hero__first" do
      assert_text "Tier 1 · Playable"
      assert_text "A snail with places to be."
      assert_text "Made in desmos by a teen Hack Clubber."
      assert_text "A game this size gets you a gift card."
    end
    assert_equal [ "Tier 2A real game", "Tier 3Fun", "Tier 4Deep", "Tier XIt took off" ], all(".hero__tier").map { |tier| tier.text.delete("\n") }
    assert_equal [ "RG35XX Pro", "Chromatic", "Analogue Pocket", "Switch 2", "PS5", "Steam Deck" ], all(".hero__prizes .hero__pick-name").map(&:text)
    assert_no_selector ".flap"
  end

  test "it walks from your first game along the tiers by itself" do
    visit root_path

    assert_selector ".hero__first[aria-pressed=true]"
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 1 · Playable · Gift cards"
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "RG35XX Pro", wait: 5
    assert_selector ".hero__pick-detail.is-picked", text: "Tier 2 · A real game · RG35XX Pro"
    assert_selector ".hero__pick-detail.is-picked", text: "Someone plays it for 5 minutes"
  end

  test "picking a prize says what its tier wants, and stays there" do
    visit root_path

    find(".hero__pick-prize", text: "PS5").click
    assert_selector ".hero__pick-detail.is-picked", text: "Tier X · It took off · PS5"
    assert_selector ".hero__pick-detail.is-picked", text: "500 players"
    assert_selector ".hero__pick-detail.is-picked", text: "like Celeste, in a browser tab"
    assert_equal "PRIZE(\"PS5\")", find(".hero__pick-shelf")["data-formula"].delete_prefix("=")

    find("body").hover # not resting on the shelf, so only the pick holds it
    sleep 4
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "PS5"

    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__pick-detail.is-picked", text: "1,000+ players"
    find("button[aria-label='Bigger prize']").click
    assert_selector ".hero__first[aria-pressed=true]"
    find("button[aria-label='Smaller prize']").click
    assert_selector ".hero__pick-prize[aria-pressed=true]", text: "Steam Deck"
  end
end
