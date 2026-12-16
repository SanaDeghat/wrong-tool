require "test_helper"

class OnboardingHelperTest < ActionView::TestCase
  include ApplicationHelper
  include ProjectsHelper

  test "every genre and twist is its own idea, with the right article, short enough for a reel" do
    ideas = onboarding_rolled_ideas
    assert_equal onboarding_genres.size * onboarding_twists.size, ideas.uniq.size
    assert_operator ideas.size, :>=, 800
    assert_includes ideas, "a snake clone where the floor is lava"
    assert_includes ideas, "an escape room about tax season"
    assert_empty onboarding_twists.select { |twist| twist.length > 31 }
    assert_empty (onboarding_genres + onboarding_twists).reject { |word| word == word.downcase }
  end

  test "the engines list is what's not allowed, and the quick answers are tools people ask about" do
    assert_includes onboarding_engines, "unity"
    assert_includes onboarding_engines, "godot"
    assert_not_includes onboarding_engines, "raylib" # not an engine, as ruled in #wrong
    assert_equal [ "Google Slides", "Google Docs", "PowerPoint", "Discord", "Notion", "CMake" ], onboarding_other_chips
    assert_empty onboarding_engines.reject { |engine| engine == engine.downcase }
  end

  test "the prize shelf is the hero's, each a real one in the shop, saying what a game needs and never hours" do
    prizes = onboarding_prizes
    assert_equal %w[giftcard rg35xx rpclassic chromatic pocket switch2 ps5 steamdeck], prizes.map { |prize| prize[:id] }
    assert prizes.all? { |prize| Console.find(prize[:id]) }
    assert_equal [ "Tier 1 · Play to the end", "Tier 2 · Win or lose", "Tier 3 · Play it twice", "Tier 4 · More to find", "Tier 5 · Keep playing", "Tier 6 · Strangers play it" ], onboarding_prize_tiers.keys
    pocket = prizes.find { |prize| prize[:id] == "pocket" }
    assert_equal({ name: "Analogue Pocket", kind: "a handheld", goal: "15 players", cheer: "The Analogue Pocket!",
                   need: "It's long. People keep playing. 15 people have played it.",
                   example: "sudo noclip, 3D horror, made in the terminal", hours: 55 }, pocket.slice(:name, :kind, :goal, :cheer, :need, :example, :hours))
    assert_equal [ 2, 10, 25, 30, 55, 100, 130, 160 ], prizes.map { |prize| prize[:hours] }, "estimates, rounded"
    gift = prizes.first
    assert_equal [ "Gift cards", "for Steam, GOG, Epic or Nintendo", "Gift cards!", nil ], gift.values_at(:name, :kind, :cheer, :image)
    assert_equal "Someone can play it to the end. 1 person has played it.", gift[:need]
    assert_equal "People you've never met play it. Two ways there: a huge game that 25 strangers play, or any game that spreads to 500 players. " \
                 "It has to be your own game: ports of someone else's don't count.", prizes.last[:need]
  end

  test "taken ideas are the rolled ones people have pledged, and how many times" do
    assert_empty onboarding_taken_ideas

    projects(:orpheus).update!(idea: "a snake clone where the floor is lava")
    projects(:ana).update!(idea: "a snake clone where the floor is lava")
    assert_equal({ "a snake clone where the floor is lava" => 2 }, onboarding_taken_ideas)
  end
end
