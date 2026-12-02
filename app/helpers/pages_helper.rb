module PagesHelper
  # Each section of the landing page is a sheet; the sheet tabs are the navigation.
  def section_names
    [ "Hero", "How it works", "Ideas", "Examples", "FAQ" ]
  end

  def hours_per_reward
    Program::HOURS_PER_REWARD
  end

  def program_dates
    Program::DATES
  end

  # "oct 2", as the dates read on the sheet.
  def sheet_date(date)
    date.strftime("%b %-d").downcase
  end

  # DATE(2026,10,2), for building formulas.
  def date_formula(date)
    "DATE(#{date.year},#{date.month},#{date.day})"
  end

  def organizer_url
    "https://cskartikey.dev/"
  end

  # The original flap, played in Google Sheets.
  def flap_url
    "https://cskartikey.dev/flap"
  end

  def hackatime_url
    "https://hackatime.hackclub.com/"
  end

  def lapse_url
    "https://lapse.hackclub.com/"
  end

  # What the idea roulette on the Ideas sheet spins through.
  def idea_genres
    [ "platformer", "rhythm game", "roguelike", "dating sim", "tower defense", "racing game",
      "puzzle game", "idle clicker", "text adventure", "fishing game", "bullet hell", "card game" ]
  end

  def idea_platforms
    [ "google sheets", "figma", "google slides", "google forms", "powerpoint", "excel",
      "pure css", "a pdf", "notion", "your inbox", "a terminal", "git commits" ]
  end

  # The hero's prize shelf, smallest to biggest. Each prize says what a game needs for it, as a target anyone can
  # check (minutes of play, then players), never hours, and never a genre, so nobody gets a recipe to copy. The example
  # is a real game that got that far: last round's ships, then games that went viral in the wrong place.
  # A prize without an image is the gift card fan, drawn in the view.
  HeroPrize = Data.define(:name, :image, :tier, :goal, :means, :example, :shot)

  def hero_prizes
    [
      HeroPrize.new("gift cards & grants", nil, "it works", "2 minutes of play", "someone can play it start to finish",
                    "a snail with places to be · made in desmos", "hero/snail.webp"),
      HeroPrize.new("RG35XX Pro", "rewards/rg35xx-pro.webp", "it works", "5 minutes of play",
                    "it has a goal, and a way to win or lose", "ISOTO, a dating sim · made in email", "hero/isoto.webp"),
      HeroPrize.new("Chromatic", "rewards/modretro-chromatic.webp", "it's fun", "10 minutes of play",
                    "people play it a second time", "ESCAPE CODE · made in ssh", "hero/escape-code.webp"),
      HeroPrize.new("Analogue Pocket", "prizes/analogue-pocket.webp", "it's fun", "20 minutes of play",
                    "levels, a story, a reason to keep going", "The Living Realm · made in a spreadsheet", "hero/living-realm.webp"),
      HeroPrize.new("Switch 2", "prizes/switch-2.webp", "people share it", "25 people play it",
                    "people you don't know find it and play", "EVERTURN · made in excel", "hero/everturn.webp"),
      HeroPrize.new("PS5", "prizes/ps5.webp", "it goes viral", "500 players",
                    "it gets posted, and people show their friends", "Celeste, in a browser tab · went viral", "hero/celeste.webp"),
      HeroPrize.new("Steam Deck", "prizes/steam-deck.webp", "it goes viral", "1,000+ players",
                    "your own game, everywhere. (ports of someone else's don't count)",
                    "DOOM, running inside a PDF · went viral", "hero/doom-pdf.webp")
    ]
  end

  def footer_credit
    "Made with ♥ by teenagers, for teenagers at Hack Club — a 501(c)(3) nonprofit and a network of 100k+ technical high schoolers."
  end

  def footer_links
    {
      "slack" => "https://hackclub.com/slack/",
      "clubs" => "https://hackclub.com/clubs/",
      "privacy" => "https://hackclub.com/privacy-and-terms",
      "fulfillment" => "https://forms.hackclub.com/bounty"
    }
  end
end
