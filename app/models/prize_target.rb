# The holiday round's prize shelf, smallest to biggest: what the landing page's hero shows, and what onboarding asks
# you to aim for. They come in tiers: 1 to 4 are about the game itself (playable, a real game, fun, deep), and tier X
# is for games that took off past people you know. Each prize says what a game needs for it, as a target anyone can check (minutes of play, then
# players), never hours, and never a genre, so nobody gets a recipe to copy. The example is a real game that got that
# far: last round's ships, then games that went viral in the wrong place. Each is a Console in the shop (console_id),
# so a pick here is a real one there. A prize without an image is the gift card fan, drawn in the view.
PrizeTarget = Data.define(:console_id, :name, :image, :tier, :goal, :means, :example, :shot) do
  def console = Console.find(console_id)

  def gift_card? = console_id == "giftcard"

  # What onboarding calls it: "Gift cards", "Analogue Pocket".
  def label = gift_card? ? "Gift cards" : name

  # "20 minutes of play" says how long someone plays; a player count says itself.
  def need
    minutes = goal[/\A(\d+) minutes of play\z/, 1]
    sentence = "#{minutes ? "Someone plays it for #{minutes} minutes" : goal.upcase_first}: #{means}"
    sentence.end_with?(".", ")") ? sentence : "#{sentence}."
  end

  # "Tier 4 · Deep" → "Tier 4" and "Deep".
  def tier_number = tier.split(" · ").first
  def tier_name = tier.split(" · ").last

  # "a snail with places to be · made in desmos" → "A snail with places to be" and "in desmos".
  def example_title = example.split(" · ").first.upcase_first
  def example_where = example.split(" · ").last.delete_prefix("made ")

  # "ISOTO, a dating sim · made in email" → "ISOTO, a dating sim, made in email"
  def example_sentence = example.sub(" · ", ", ")

  def self.find(console_id) = ALL.find { |target| target.console_id == console_id }
end

PrizeTarget::ALL = [
  PrizeTarget.new("giftcard", "gift cards & grants", nil, "Tier 1 · Playable", "2 minutes of play", "someone can play it start to finish",
                  "a snail with places to be · made in desmos", "hero/snail.webp"),
  PrizeTarget.new("rg35xx", "RG35XX Pro", "rewards/rg35xx-pro.webp", "Tier 2 · A real game", "5 minutes of play",
                  "it has a goal, and a way to win or lose", "ISOTO, a dating sim · made in email", "hero/isoto.webp"),
  PrizeTarget.new("chromatic", "Chromatic", "rewards/modretro-chromatic.webp", "Tier 3 · Fun", "10 minutes of play",
                  "people play it a second time", "ESCAPE CODE · made in ssh", "hero/escape-code.webp"),
  PrizeTarget.new("pocket", "Analogue Pocket", "prizes/analogue-pocket.webp", "Tier 4 · Deep", "20 minutes of play",
                  "levels, a story, a reason to keep going", "The Living Realm · made in a spreadsheet", "hero/living-realm.webp"),
  PrizeTarget.new("switch2", "Switch 2", "prizes/switch-2.webp", "Tier X · It took off", "25 people play it",
                  "people you don't know find it and play", "EVERTURN · made in excel", "hero/everturn.webp"),
  PrizeTarget.new("ps5", "PS5", "prizes/ps5.webp", "Tier X · It took off", "500 players",
                  "it gets posted, and people show their friends", "Celeste, in a browser tab · went viral", "hero/celeste.webp"),
  PrizeTarget.new("steamdeck", "Steam Deck", "prizes/steam-deck.webp", "Tier X · It took off", "1,000+ players",
                  "your own game, everywhere. (ports of someone else's don't count)",
                  "DOOM, running inside a PDF · went viral", "hero/doom-pdf.webp")
].freeze
