# The holiday round's prize shelf, smallest to biggest: what the landing page's hero shows, and what onboarding asks
# you to aim for. They come in six tiers, each named for what a player does with the game (plays it to the end, wins or
# loses, plays it twice...), and each asks for real people to have played it (goal), so feedback starts with the first
# game. Hours still pay for every prize in the shop; a tier is what a game of about that many hours looks like. Tier 6
# has two ways in (route): a huge game strangers play, or any game that spreads. Never hours here, and never a genre,
# so nobody gets a recipe to copy. The example is a real game a teen made in the wrong tool. Each is a Console in the
# shop (console_id), so a pick here is a real one there. A prize without an image is the gift card fan, drawn in the view.
PrizeTarget = Data.define(:console_id, :name, :image, :tier, :goal, :means, :example, :shot, :route) do
  def initialize(route: nil, **rest) = super

  def console = Console.find(console_id)

  def gift_card? = console_id == "giftcard"

  # What onboarding calls it: "Gift cards", "Analogue Pocket".
  def label = gift_card? ? "Gift cards" : name

  # What the game is, then who has played it: "You can win it or lose it. 3 people have played it." Tier 6 says its
  # two ways in instead.
  def need = "#{means} #{route || played}"

  # "3 players" → "3 people have played it."
  def played
    count = goal.to_i
    "#{count == 1 ? "1 person has" : "#{count} people have"} played it."
  end

  # "Tier 4 · More to find" → "Tier 4" and "More to find".
  def tier_number = tier.split(" · ").first
  def tier_name = tier.split(" · ").last

  # "a snail with places to be · made in desmos" → "A snail with places to be" and "in desmos".
  def example_title = example.split(" · ").first.upcase_first
  def example_where = example.split(" · ").last.delete_prefix("made ")

  # "The Atrium, a murder mystery · made in PowerPoint" → "The Atrium, a murder mystery, made in PowerPoint"
  def example_sentence = example.sub(" · ", ", ")

  def self.find(console_id) = ALL.find { |target| target.console_id == console_id }
end

PrizeTarget::TOP_ROUTE = "Two ways there: a huge game that 25 strangers play, or any game that spreads to 500 players."

PrizeTarget::ALL = [
  PrizeTarget.new("giftcard", "gift cards & grants", nil, "Tier 1 · Play to the end", "1 player", "Someone can play it to the end.",
                  "a snail with places to be · made in desmos", "hero/snail.webp"),
  PrizeTarget.new("rg35xx", "RG35XX Pro", "rewards/rg35xx-pro.webp", "Tier 2 · Win or lose", "3 players",
                  "You can win it or lose it.", "Lunar Lander · made in Desmos", "hero/lunar-lander.webp"),
  PrizeTarget.new("rpclassic", "Pocket Classic", "rewards/retroid-pocket-classic.webp", "Tier 3 · Play it twice", "5 players",
                  "It's fun enough to play twice.", "The Atrium, a murder mystery · made in PowerPoint", "hero/atrium.webp"),
  PrizeTarget.new("chromatic", "Chromatic", "rewards/modretro-chromatic.webp", "Tier 4 · More to find", "10 players",
                  "It has more to find: levels, or a story.", "The Living Realm, an RPG · made in a spreadsheet", "hero/living-realm.webp"),
  PrizeTarget.new("pocket", "Analogue Pocket", "prizes/analogue-pocket.webp", "Tier 5 · Keep playing", "15 players",
                  "It's long. People keep playing.", "sudo noclip, 3D horror · made in the terminal", "hero/sudo-noclip.webp"),
  PrizeTarget.new("switch2", "Switch 2", "prizes/switch-2.webp", "Tier 6 · Strangers play it", "25+ strangers",
                  "People you've never met play it.", "DOOM · made inside a PDF", "hero/doom-pdf.webp", PrizeTarget::TOP_ROUTE),
  PrizeTarget.new("ps5", "PS5", "prizes/ps5.webp", "Tier 6 · Strangers play it", "25+ strangers",
                  "People you've never met play it.", "Celeste · made in a browser tab", "hero/celeste.webp", PrizeTarget::TOP_ROUTE),
  PrizeTarget.new("steamdeck", "Steam Deck", "prizes/steam-deck.webp", "Tier 6 · Strangers play it", "25+ strangers",
                  "People you've never met play it.", "DOOM · made inside a PDF", "hero/doom-pdf.webp",
                  "#{PrizeTarget::TOP_ROUTE} It has to be your own game: ports of someone else's don't count.")
].freeze
