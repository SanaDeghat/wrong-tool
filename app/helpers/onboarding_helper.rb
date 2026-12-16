module OnboardingHelper
  # The four questions, one per cell down column A.
  def onboarding_steps
    [
      { id: "tool", label: "Platform", question: "Pick your platform.",
        help: "Anything not made for making games counts. Game engines don't. You can switch later." },
      { id: "idea", label: "Project", question: "What are you building?",
        help: "You can switch it later. Just start something for now :)" },
      { id: "prize", label: "Prize", question: "What are you aiming for first?",
        help: "Start with a game someone can play to the end. It gets you a prize, and you can move up any time: nothing locks. Ship by #{Program::DATES.end.strftime("%b %-d")}." },
      { id: "commit", label: "Commit", question: "Set your pace.",
        help: "45 minutes a day is where most people start. Pick when you build, then sign your pledge." }
    ]
  end

  # Before signing, someone not signed in yet goes through Clippy's portal (onboarding/_portal): real Hack Clubbers,
  # real prizes from #treasure-cove, then their email and the hold that signs. Photos are from Hack Club events.
  PORTAL_PEOPLE = [
    [ "01.jpg", "Everyone at a Hack Club hackathon" ], [ "02.jpg", "Teenagers hacking at a hackathon" ],
    [ "03.jpg", "Friends in propeller hats" ], [ "04.jpg", "On the beach after a hackathon" ],
    [ "05.jpg", "A whole hackathon" ], [ "09.jpg", "A team photo" ]
  ].map { |file, alt| { image: "portal/people/#{file}", alt: } }.freeze

  PORTAL_PRIZES = [
    [ "01-macbook", "MacBook!!", "stardance" ], [ "02-console", "handheld console", "wrong" ], [ "03-hackpad", "hackpad kit", "stardance" ],
    [ "04-goggles", "FPV goggles", "forge" ], [ "05-tamagotchi", "tamagotchi :)", "milkyway" ], [ "06-controller", "first controller", "embassy" ]
  ].map { |file, what, from| { image: "portal/treasure/#{file}.jpg", what:, from: } }.freeze

  def portal_people = PORTAL_PEOPLE

  # The three facts among the photos in "This is Hack Club.", each a cell of its own.
  PORTAL_FACTS = [
    { big: "100k+", small: "high schoolers who make things", tone: "red" },
    { big: "Free", small: "a nonprofit. You never pay.", tone: "blue" },
    { big: "Every day", small: "in the group chat (Slack), and at hackathons", tone: "yellow" }
  ].freeze

  # The wall, in order: photos with the facts among them, and your game in the middle of the second row.
  def portal_wall
    people, facts = PORTAL_PEOPLE, PORTAL_FACTS
    [ people[0], people[1], facts[0], people[2], people[3],
      facts[1], people[4], :you, people[5], facts[2] ]
  end
  def portal_prizes = PORTAL_PRIZES

  # Each wrong tool, the endings the idea slot machine rolls for it, and how its hours are tracked (Lapse recordings,
  # or the Hackatime editor plugin for code; Other decides by the name you give it).
  def onboarding_tools
    [
      { id: "spreadsheet", name: "Spreadsheet", extension: ".xlsx", tracker: "lapse",
        phrases: [ "in Google Sheets", "in an Excel workbook", "drawn with conditional formatting", "where every cell is a pixel",
                   "that runs on checkboxes", "powered by iterative calc" ] },
      { id: "figma", name: "Figma", extension: ".fig", tracker: "lapse",
        phrases: [ "in Figma prototypes", "where frames are rooms", "run on Figma variables", "played in Present mode" ] },
      { id: "email", name: "Email", extension: ".eml", tracker: "lapse",
        phrases: [ "played over email", "where every reply is a turn", "run by inbox filters", "in your drafts folder" ] },
      { id: "ssh", name: "SSH", extension: ".sh", tracker: "hackatime",
        phrases: [ "over SSH", "in a login shell", "hiding in .bash_profile", "for a bare terminal" ] },
      { id: "shaders", name: "Shaders", extension: ".glsl", tracker: "hackatime",
        phrases: [ "in one fragment shader", "where state is pixels", "in a single GLSL file", "running only on the GPU" ] },
      { id: "other", name: "Other", extension: ".???", tracker: nil, phrases: [] }
    ].map { |tool| tool.merge(preposition: Project.preposition_for(tool[:id]), tracker_label: onboarding_tracker_label(tool[:tracker])) }
  end

  # Tools made for making games: the one answer to "does X count?" that's no. Matched as whole words in what you
  # type under Other.
  def onboarding_engines
    [ "unity", "unreal", "godot", "gamemaker", "game maker", "construct", "rpg maker", "pygame", "phaser", "love2d",
      "pico-8", "pico8", "scratch", "roblox", "bevy", "monogame", "libgdx", "cocos", "defold", "playcanvas", "babylon",
      "kaboom", "kaplay", "gdevelop", "stencyl", "renpy", "ren'py", "twine", "bitsy", "cryengine", "o3de", "flax",
      "game engine", "arcade library", "ursina", "panda3d", "heaps", "haxeflixel", "flixel", "melonjs", "excalibur" ]
  end

  # Quick answers under Other: the tools people keep asking about. Tapping one picks it.
  def onboarding_other_chips
    [ "Google Slides", "Google Docs", "PowerPoint", "Discord", "Notion", "CMake" ]
  end

  # What a tile says about its hours. Code in an editor counts through the Hackatime plugin; everything else is
  # recorded with Lapse, and one project can have both (Apps Script in an editor, formulas in the sheet).
  def onboarding_tracker_label(tracker)
    tracker == "hackatime" ? "Hackatime plugin" : "Lapse, or Hackatime for code"
  end

  # A4's answers: minutes a day (with how the chip reads), and when you usually build (with when Clippy checks in).
  def onboarding_paces
    [ [ 20, "20 min" ], [ 45, "45 min" ], [ 60, "1 hr" ], [ 120, "2 hrs" ], [ 180, "3 hrs" ] ]
  end

  def onboarding_build_times
    [ [ "after school", "after school" ], [ "evening", "every evening" ], [ "late night", "late at night" ],
      [ "weekends", "on weekends" ] ]
  end

  def onboarding_genres
    [ "dungeon crawler", "platformer", "roguelike", "rhythm game", "tower defense", "farming sim", "racing game",
      "text adventure", "puzzle game", "idle clicker", "pet simulator", "bullet hell", "murder mystery", "fishing game",
      "card battler", "escape room", "snake clone", "heist game", "dating sim", "golf game" ]
  end

  # The third reel: a twist that follows any genre ("a snake clone where the floor is lava") and reads before the
  # tool ("... in Spreadsheet"). Kept to 31 characters so the longest fits a phone-width reel.
  def onboarding_twists
    [ "where you play the villain", "set in a haunted laundromat", "about a very tired wizard", "with only one button",
      "where gravity flips every turn", "starring a sentient toaster", "set entirely underwater", "where you can't see yourself",
      "that plays itself when you stop", "set in a dentist's waiting room", "with a goose that steals things", "set on a moving train",
      "where time runs backwards", "about tax season", "where the enemies are polite", "with a disappointed narrator",
      "set during a thunderstorm", "where you're the final boss", "where the floor is lava", "about a cat who's late for work",
      "set inside a vending machine", "where dying makes you stronger", "with a tutorial that lies", "set in a library after hours",
      "where everything is on fire", "about escaping a group chat", "starring a haunted pencil", "where the map keeps shrinking",
      "set at the end of a school day", "where your shadow plays too", "about a snail with places to be", "where the music is the enemy",
      "set on a giant pizza", "where you only move backwards", "about a ghost learning to cook", "where the sun never comes up",
      "with one life and no restarts", "where every level is a lie", "set in a submarine with a leak", "about a very small knight" ]
  end

  # Every idea the reels can land on, as the pledge stores it: "a snake clone where the floor is lava".
  def onboarding_rolled_ideas
    onboarding_genres.product(onboarding_twists).map { |genre, twist| "#{article_for(genre)} #{genre} #{twist}" }
  end

  # Rolled ideas someone's already pledged (in any tool), and how many times. The roller steers clear of ones pledged
  # twice, so at most two people end up building the same thing.
  def onboarding_taken_ideas
    Project.where(idea: onboarding_rolled_ideas).group(:idea).count
  end

  def article_for(noun)
    noun.match?(/\A[aeiou]/i) ? "an" : "a"
  end

  # The prizes to aim for: the hero's shelf (PrizeTarget), a gift card up to a Steam Deck, each with what a game needs
  # for it, a real game that got there, and our estimate of the hours it takes (onboarding_estimate), which the pace
  # step's finish date counts from too. The colour and extras are picked in the shop later.
  def onboarding_prizes
    PrizeTarget::ALL.map do |target|
      console = target.console
      { id: console.id, name: target.label, full: console.full, tier: target.tier, goal: target.goal, need: target.need,
        example: target.example_sentence, example_title: target.example_title, example_where: target.example_where,
        shot: target.shot, image: target.image, alt: console.alt,
        kind: target.gift_card? ? "for Steam, GOG, Epic or Nintendo" : "#{article_for(console.kind_label)} #{console.kind_label.downcase}",
        cheer: target.gift_card? ? "Gift cards!" : "The #{target.label}!",
        delivery: target.gift_card? ? "sends it to your email" : "mails it to you", hours: onboarding_estimate(console.hours_for) }
    end
  end

  # A round number of hours, since it's only an estimate: exact up to 10, then to the nearest 5 (53 → 55).
  def onboarding_estimate(hours) = hours <= 10 ? hours.ceil : (hours / 5.0).round * 5

  # The shelf in its tiers: "Tier 1 · Play to the end" up to "Tier 6 · Strangers play it".
  def onboarding_prize_tiers = onboarding_prizes.group_by { |prize| prize[:tier] }
end
