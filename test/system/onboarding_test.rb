require "application_system_test_case"

class OnboardingTest < ApplicationSystemTestCase
  include OnboardingHelper

  test "Start building in the app bar and the hero both open onboarding" do
    visit root_path
    assert_selector "a.app-bar__build-button[href='#{onboarding_path}']"
    assert_selector "a.hero__cta[href='#{onboarding_path}']"

    find(".app-bar__build-button").click
    assert_current_path onboarding_path
    assert_selector "h2", text: "Pick your platform."
  end

  test "picking a tool, an idea and a prize, then signing in with Hack Club" do
    mock_hack_club_auth
    visit onboarding_path
    # Clippy says hi first, with the sheet faded behind him; asking "In what?" explains, then the platforms light up.
    assert_selector ".onboarding[data-intro]"
    assert_selector ".clippy-box__line", text: "Hi! I'm Clippy. It looks like you're trying to make a game."
    click_on "In what?"
    assert_selector ".clippy-box__line", text: "In the wrong tool!"
    click_on "Let's go"
    assert_no_selector ".onboarding[data-intro]"
    assert_selector ".clippy-box__line", text: "Pick your platform"
    assert_selector ".formula-bar__name", exact_text: "A1"
    assert_selector ".app-bar__progress", exact_text: "Step 1 of 4"

    # Each tile says where its hours come from.
    assert_selector ".onboarding-tool[data-tool=spreadsheet] .onboarding-tool__tracker", exact_text: "Lapse, or Hackatime for code"
    assert_selector ".onboarding-tool[data-tool=ssh] .onboarding-tool__tracker", exact_text: "Hackatime plugin"
    assert_selector ".onboarding-tool[data-tool=other] .onboarding-tool__tracker", exact_text: "Lapse, or Hackatime for code"
    click_on "SSH"
    assert_selector "h2", text: "What are you building?"
    # He reacts to the tool while the reels spin, then reads out where they land.
    assert_selector ".onboarding-row[data-state=done]", text: "SSH"

    assert_button "Roll again", wait: 10
    assert_selector ".clippy-box__line", text: "?!"
    idea = find(".formula-bar__content").text.delete_prefix('="').delete_suffix('"')
    assert_match(/\Aan? .+/, idea)
    genre, setting, twist = all(".onboarding-reel").map(&:text)
    assert_includes onboarding_genres, genre
    assert_includes onboarding_twists, twist
    assert_equal "#{genre} #{setting}, #{twist}", idea.delete_prefix("a ").delete_prefix("an ")
    pledged = "#{genre} #{twist}"
    click_on "Use this idea"

    # Your first goal (the gift card, a teen's real game), then the tiers past it in order, each with a target.
    assert_selector "h2", text: "What are you aiming for first?"
    assert_selector ".onboarding-row[data-state=active]", text: "Start with a game someone can play to the end. It gets you a prize, and you can move up any time: nothing locks."
    assert_selector ".onboarding-row[data-state=active]", text: "Ship by Jan 31."
    assert_selector ".clippy-box__line", text: "Start here. A game someone can finish is a real game, and it gets you a prize.", wait: 10
    assert_equal [ "tier 2 · win or lose", "tier 3 · play it twice", "tier 4 · more to find", "tier 5 · keep playing", "tier 6 · strangers play it" ], all(".onboarding-prizes__tier-name").map { |tier| tier.text.downcase }
    assert_equal [ "RG35XX Pro", "Pocket Classic", "Chromatic", "Analogue Pocket", "Switch 2", "PS5", "Steam Deck" ], all(".onboarding-prize__name").map(&:text)
    assert_selector ".onboarding-prizes__more-title", text: "After your first game"
    assert_no_selector ".onboarding-prizes__more", text: /\bhrs?\b|hours/, wait: 0 # the rows show targets; the estimate is on the card
    within ".onboarding-prize-target:not([hidden])" do
      assert_text "Your first goal · Tier 1 · Play to the end"
      assert_text "A snail with places to be."
      assert_text "Someone can play it to the end. 1 person has played it."
      assert_text "Made in desmos by a teen Hack Clubber."
      assert_button "Aim for this"
    end
    find(".onboarding-prize", text: "Analogue Pocket").hover
    assert_selector ".onboarding-prize-target", count: 1, text: "Tier 5 · Keep playing"
    assert_selector ".onboarding-prize-target", count: 1, text: "It's long. People keep playing. 15 people have played it."
    assert_selector ".onboarding-prize-target", text: "Made in the terminal by a teen Hack Clubber. When you ship, a real person plays yours."
    assert_selector ".onboarding-prize-target", text: "We estimate about 55 hrs of building. It's a guess: some games take less, some more."
    assert_selector ".formula-bar__content", exact_text: '=PRIZE("Analogue Pocket")'
    find(".onboarding-prize", text: "PS5").hover
    assert_selector ".onboarding-prize-target", count: 1, text: "People you've never met play it. Two ways there: a huge game that 25 strangers play, or any game that spreads to 500 players."
    assert_selector ".onboarding-prize-target", text: "Made in a browser tab by a teen Hack Clubber."
    click_on "Analogue Pocket"
    assert_selector ".onboarding-prize[data-claimed]", text: "Analogue Pocket", visible: :all

    assert_selector "h2", text: "Set your pace.", wait: 0.5
    assert_selector ".app-bar__progress", exact_text: "Step 4 of 4"
    assert_selector ".clippy-box__line", text: "The Analogue Pocket! Finish your game and Hack Club mails it to you."

    # The pace starts at 45 min; when you build is yours to pick, so there's nothing to sign yet.
    assert_equal [ "20 min", "45 min", "1 hr", "2 hrs", "3 hrs" ], all(".onboarding-chip").first(5).map(&:text)
    assert_checked_field "45 min", visible: :all
    assert_button "Sign with Hack Club", disabled: true
    assert_selector ".onboarding-commit__sign-hint", text: "Pick a time first."
    assert_selector ".onboarding-pledge__signature", visible: :hidden
    assert_selector ".onboarding-pledge__text", text: /and ship an? #{Regexp.escape(pledged)}/
    assert_selector ".onboarding-pledge__text", text: "every day and ship"
    assert_selector ".onboarding-pledge__text", text: "over SSH by"
    assert_selector ".onboarding-pledge__accountable", text: "Clippy will check in to keep you on track."
    assert_selector ".onboarding-pledge__tracker", exact_text: "Hours come from the Hackatime plugin in your editor."

    find(".onboarding-chip", text: "45 min").click
    assert_selector ".onboarding-pledge__text", text: "I'll build 45 min every day"
    # The browser's own today: after wrong tool ends, it says so.
    assert_selector ".onboarding-commit__finish", text: /\AAbout 55 hrs at 45 min a day: you'd finish by [A-Z][a-z]{2} \d+\.( That's after wrong tool ends on Jan 31\.)?\z/
    assert_selector ".onboarding-commit__sign-hint", text: "Pick a time first."
    assert_selector ".formula-bar__content", text: /\A=SHIP\("#{Regexp.escape(pledged)}","SSH",DATE\(\d+,\d+\)\)\z/
    assert_button "Sign with Hack Club", disabled: true
    find(".onboarding-chip", text: "evening").click
    assert_selector ".app-bar__title", text: /\.sh\z/
    assert_selector ".onboarding-commit__sign-hint", text: "It's free, and you're right back here after."
    assert_selector ".onboarding-pledge__accountable", text: "Clippy will check in every evening to keep you on track."

    # Before signing, Clippy opens a portal: who runs Wrong Tool, the prizes, then what signing makes.
    assert_selector ".clippy-box__line", text: "I'll check in every evening."
    click_on "Show me"
    # Hack Club, as a sheet that zooms out from your game: three facts and six photos around it, then Clippy.
    assert_selector ".portal[data-scene=people]", text: "This is Hack Club."
    assert_selector ".portal__cell--photo img", count: 6
    assert_selector ".portal__cell--you", text: /\AYou\s+an? .+, in SSH\z/i
    assert_equal [ "100k+", "Free", "Every day" ], all(".portal__fact-big").map(&:text)
    assert_selector ".portal__people-lead", text: "a community of teenagers who make things, like you"
    assert_selector ".clippy-box__line", text: "That's your game, in the middle of everyone's.", wait: 5
    click_on "Whoa. And the prizes?"
    assert_selector ".portal[data-scene=treasure]", text: "The prizes are real."
    assert_selector ".portal__polaroid[data-ours]", text: "#wrong"
    click_on "Okay, I'm in"
    assert_selector ".portal[data-scene=signup]", text: "One account for all of Hack Club."
    assert_selector ".clippy-box__line", text: "Last thing: your email."

    # Back out to the pledge and in again, straight to the people.
    click_on "Back to my pledge"
    assert_no_selector ".portal"
    click_on "Sign with Hack Club"
    assert_selector ".portal[data-scene=people]"
    # A click anywhere finishes his line, and the next one moves him on, the same as his one button.
    # (the first click settles the zoom, if it's still going)
    3.times { find("#portal-people-title").click unless page.has_selector?(".portal[data-scene=treasure]", wait: 0.3) }
    assert_selector ".portal[data-scene=treasure]"
    2.times { find("#portal-treasure-title").click }
    assert_selector ".portal[data-scene=signup]"

    # Your email is the one field, with the hold under it (waiting, till there's an address) and what's next below.
    assert_selector ".portal__field-note", text: "Hack Club emails you a 6-digit code here."
    assert_selector ".portal__hold[data-waiting]"
    assert_equal [ "Hold to sign", "Type the code from your inbox", "Back here: pledge signed, Day 1" ],
                 all(".portal__next li").map { |item| item.text.lines.first.strip }
    # Holding without an email asks for one.
    hold_sign_button(seconds: 0.3)
    assert_selector ".portal__field-note", text: "Type your email first. That's where your code goes."
    fill_in "Your email", with: "heidi@example"
    hold_sign_button(seconds: 0.3)
    assert_selector ".portal__field-note", text: "That doesn't look like an email yet. It needs an @ and a dot, like you@example.com."
    assert_current_path onboarding_path

    # A slip in the domain gets an offer to fix it.
    fill_in "Your email", with: "heidi@gmial.com"
    assert_no_selector ".portal__email[data-ok]"
    click_on "heidi@gmail.com?"
    assert_field "Your email", with: "heidi@gmail.com"

    fill_in "Your email", with: "heidi@example.com"
    assert_selector ".portal__email[data-ok]"
    assert_no_selector ".portal__hold[data-waiting]"
    assert_equal onboarding_path, find("#onboarding-email").ancestor("form").find("input[name=origin]", visible: :all).value

    # Letting go early runs it back.
    hold_sign_button(seconds: 0.4)
    assert_button "Hold until it fills"
    assert_no_selector ".onboarding-handoff[data-open]"

    hold_sign_button(seconds: 1.6)

    # Holding inks the pledge, the sheet breaks apart, and it's off to Hack Club with your email: the dialog names
    # the real address and what to do there, and counts down.
    assert_selector ".onboarding[data-breaking]"
    assert_selector ".onboarding-shatter__tile", minimum: 10, visible: :all
    assert_selector ".onboarding-handoff[data-open]", text: "Sign in with Hack Club"
    assert_selector ".onboarding-handoff__lead",
                    text: "Taking you to auth.hackclub.com as heidi@example.com. Check the address bar: that's the only place you type your code."
    assert_selector ".onboarding-handoff__cell", exact_text: "A4"
    assert_selector ".onboarding-handoff__next", text: "Six digits, sent to heidi@example.com."
    assert_selector ".onboarding-handoff__formula", exact_text: '=SIGN_IN("heidi@example.com") → #LOADING'
    assert_selector ".onboarding-handoff__status", text: /\AGoing by itself in \d…\z/

    # Back from Hack Club Auth, signed in, with the answers from before the trip: the pledge signs itself.
    assert_selector ".onboarding-commit[data-pledged]", wait: 8
    assert_current_path onboarding_path
    assert_selector ".onboarding-pledge__name", exact_text: "Heidi"
    assert_selector ".clippy-box__line", text: "Signed. I'll check in every evening to keep you on track."
    assert_selector ".formula-bar__content", text: /→ TRUE\z/
    assert_selector ".app-bar__progress", exact_text: "Day 1"

    # Then the pledge is saved as your project, and that's where you land.
    assert_current_path project_path, wait: 5
    project = User.find_by!(hca_id: "ident!heidi").project
    assert_equal [ "ssh", "SSH", "Analogue Pocket", 45, "evening" ],
                 [ project.tool, project.tool_name, project.console.full, project.pace_minutes, project.build_time ]
    assert_equal pledged, project.idea.delete_prefix("a ").delete_prefix("an ")
    assert_selector "h1", text: /\AAn? #{Regexp.escape(pledged)} over SSH\z/
    assert_selector ".project__day", text: "Day 1"
    assert_selector ".sheet-tab--project[aria-current=page]", text: /over SSH\z/
    assert_link "New game", href: new_project_path
  end

  test "a click anywhere finishes Clippy's line, then takes his way forward, but never picks for you" do
    visit onboarding_path
    execute_script("matchMedia = () => ({ matches: false })")
    find(".formula-bar").click
    assert_selector ".clippy-box__line", exact_text: "Hi! I'm Clippy. It looks like you're trying to make a game."
    assert_selector ".onboarding[data-intro]"
    find(".formula-bar").click
    assert_no_selector ".onboarding[data-intro]"
    assert_selector ".clippy-box__line", text: "Pick your platform"

    # The idea's yours to decide: a click only finishes his line.
    click_on "SSH"
    assert_button "Roll again", wait: 5
    find(".formula-bar").click
    assert_selector "h2", text: "What are you building?"
  end

  test "a pledge this tab remembers but that never became a project is there to sign again, not a dead end" do
    mock_hack_club_auth
    visit onboarding_path
    execute_script(<<~JS)
      sessionStorage.setItem("wrong-tool:onboarding", JSON.stringify({ step: 4, tool: "ssh", custom: "", genre: "heist game",
        phrase: "over SSH", twist: "where the floor is lava", idea: "a heist game over SSH, where the floor is lava", ideaTool: "ssh",
        ideaOwn: false, ideaSkipped: false, prize: "miyoo", pace: 45, buildTime: "evening", pledged: true, signedOn: "2026-10-07" }))
      const form = document.createElement("form"); form.method = "post"; form.action = "/auth/hackclub"; document.body.append(form); form.submit()
    JS
    assert_current_path onboarding_path
    assert_selector ".onboarding-commit__sign-hint", text: "Holding signs your name to this pledge."

    # Signed in, with no project saved: not pledged after all. The pledge is filled in, waiting to be signed.
    assert_no_selector ".onboarding-commit[data-pledged]"
    assert_button "Hold to sign with Hack Club"
    assert_selector ".onboarding-pledge__text", text: "and ship a heist game where the floor is lava over SSH"
    assert_selector ".sheet-tab[aria-disabled=true]", text: "My project"
  end

  test "a quick answer under Other is one tap" do
    visit onboarding_path
    click_on "Other"
    within(".onboarding-tool__chips") { click_on "Discord" }

    assert_selector "h2", text: "What are you building?"
    assert_selector ".onboarding-row[data-state=done]", text: "Discord"
    assert_selector ".onboarding-tool[data-tool=other] .onboarding-tool__name", exact_text: "Discord", visible: :all
  end

  test "rolling steers clear of ideas two people have pledged, and ones you've rolled already" do
    visit onboarding_path
    click_on "Spreadsheet"
    assert_button "Roll again", wait: 10

    # Everything's been pledged twice except one idea, pledged once, and one nobody's pledged: that's the next roll.
    mark_taken(except: { "a snake clone where the floor is lava" => 0, "an escape room about tax season" => 1 })
    click_on "Roll again"
    assert_button "Roll again", wait: 10
    assert_equal [ "snake clone", "where the floor is lava" ], all(".onboarding-reel").map(&:text).values_at(0, 2)
    assert_selector ".onboarding-idea__article", text: "a"

    # That one's been rolled now, so the once-pledged idea comes up next.
    click_on "Roll again"
    assert_button "Roll again", wait: 10
    assert_equal [ "escape room", "about tax season" ], all(".onboarding-reel").map(&:text).values_at(0, 2)
    assert_selector ".onboarding-idea__article", text: "an"
    assert_selector ".formula-bar__content", text: /\A="an escape room .*, about tax season"\z/
  end

  test "Other asks for the tool's name, and its pledge says Lapse unless the name sounds like code" do
    visit onboarding_path
    assert_selector ".onboarding-row__help", text: "Anything not made for making games counts. Game engines don't."
    click_on "Other"
    assert_no_selector ".onboarding-tool__verdict", visible: :visible

    # A game engine is the one answer that's no: Clippy says so, and the arrow won't take it.
    fill_in "Which tool?", with: "Unity"
    assert_selector ".onboarding-tool__verdict[data-kind=engine]", exact_text: "Unity? That's a game engine, so it's the right tool. Pick something stranger."
    assert_selector ".onboarding-tool__mood", exact_text: "clippy is unmoved."
    assert_button "Use this tool", disabled: true
    find_field("Which tool?").send_keys(:enter)
    assert_selector ".formula-bar__name", exact_text: "A1"

    fill_in "Which tool?", with: "Google Slides"
    assert_selector ".onboarding-tool__verdict[data-kind=yes]",
                    exact_text: "Google Slides? Yes, that counts. Code in an editor counts through the Hackatime plugin. Everything else, record with Lapse."
    assert_selector ".onboarding-tool__mood", exact_text: "clippy is intrigued."
    assert_selector ".formula-bar__content", exact_text: %(=PICK("Google Slides"))
    click_on "Use this tool"

    assert_selector "h2", text: "What are you building?"
    assert_selector ".onboarding-row[data-state=done]", text: "Google Slides"
    assert_button "Roll again", wait: 10
    click_on "Use this idea"
    click_on "RG35XX Pro"
    assert_selector ".onboarding-pledge__tracker",
                    exact_text: "Hours come from Lapse recordings, or the Hackatime plugin for any code you write in an editor."

    # Back at A1, tapping the Other tile (now named for your tool) reopens its field: a code-sounding name flips the tracker.
    find(".onboarding-row__summary", text: "Platform").click
    find(".onboarding-tool[data-tool=other] .onboarding-tool__button").click
    fill_in "Which tool?", with: "CMake"
    click_on "Use this tool"
    assert_button "Roll again", wait: 10
    click_on "Use this idea"
    assert_selector ".onboarding-pledge__tracker", exact_text: "Hours come from the Hackatime plugin in your editor."
  end

  test "writing your own idea, or skipping it for later" do
    visit onboarding_path
    click_on "Email"
    click_on "I have one"
    find("[aria-label='Your idea']").fill_in with: "a heist game in my drafts"
    click_on "Use my idea"
    assert_selector ".onboarding-row[data-state=done]", text: "A heist game in my drafts"

    all(".onboarding-row__summary")[1].click
    click_on "Decide later"
    assert_selector ".onboarding-row[data-state=done]", text: "Not decided yet"
  end

  test "a skipped idea ships as something cursed, and weekends only count weekends" do
    visit onboarding_path
    click_on "Figma"
    click_on "Decide later"
    click_on "RG35XX Pro"

    assert_selector ".onboarding-pledge__text", text: "and ship something cursed in Figma"
    find(".onboarding-chip", text: "3 hrs").click
    weekdays = find(".onboarding-commit__finish").text
    find(".onboarding-chip", text: "weekends").click
    assert_not_equal weekdays, find(".onboarding-commit__finish").text
    assert_selector ".onboarding-pledge__text", text: "I'll build 3 hrs every weekend day"
    assert_selector ".formula-bar__content", text: /\A=SHIP\("something cursed","Figma",DATE/
  end


  test "someone already signed in to Hack Club sees their name go on as they hold, before signing in here" do
    mock_hack_club_auth
    with_whoami(signed_in: true, email: "heidi@hackclub.com", first_name: "Heidi") do
      visit onboarding_path
      click_on "Email"
      click_on "Decide later"
      click_on "RG35XX Pro"
      find(".onboarding-chip", text: "1 hr").click
      find(".onboarding-chip", text: "late night").click
      # Already in Hack Club: the portal goes straight to signing, with their email already in.
      click_on "Sign with Hack Club"
      assert_selector ".portal[data-scene=signup]"
      assert_selector ".clippy-box__line", text: "You're already in Hack Club, so this takes a second."
      assert_field "Your email", with: "heidi@hackclub.com", readonly: true

      button = find(".portal__hold")
      page.driver.browser.action.click_and_hold(button.native).perform
      assert_selector ".onboarding-pledge__name", text: /\AH/
      sleep 1.4
      page.driver.browser.action.release.perform

      # Signed in to Hack Club already, so no email to ask for: the handoff says it's quick, and off it goes.
      assert_selector ".onboarding-handoff[data-open]", text: "You're already signed in to Hack Club as Heidi, so this takes a second."
      # "Go now" doesn't wait for the countdown.
      click_on "Go now"
      assert_selector ".onboarding-commit[data-pledged]", wait: 8
      assert_selector ".onboarding-pledge__name", exact_text: "Heidi"
      assert_selector ".clippy-box__line", text: "Signed. I'll check in late at night to keep you on track."
      assert_current_path project_path, wait: 5
    end
  end

  test "tapping the sign button twice signs it for you" do
    mock_hack_club_auth
    with_whoami(signed_in: true, email: "heidi@hackclub.com", first_name: "Heidi") do
      visit onboarding_path
      click_on "Email"
      click_on "Decide later"
      click_on "RG35XX Pro"
      find(".onboarding-chip", text: "1 hr").click
      find(".onboarding-chip", text: "late night").click

      click_on "Sign with Hack Club"
      click_on "Hold to sign your pledge"
      assert_button "Hold until it fills"
      assert_no_selector ".onboarding-commit[data-pledged]"

      click_on "Hold until it fills"
      assert_button "Signing…"
      assert_selector ".onboarding-commit[data-pledged]", wait: 8
      assert_current_path project_path, wait: 5
    end
  end

  private
    # Presses the portal's sign button and keeps it down, the way you'd hold it.
    def hold_sign_button(seconds:)
      button = find(".portal__hold")
      page.driver.browser.action.click_and_hold(button.native).perform
      sleep seconds
      page.driver.browser.action.release.perform
    end

    # Hack Club Auth's whoami, answering with `identity` (a data: URL stands in for it).
    def with_whoami(**identity)
      config = Rails.application.config.x
      config.hack_club_auth_whoami_url = "data:application/json,#{ERB::Util.url_encode(identity.to_json)}"
      yield
    ensure
      config.hack_club_auth_whoami_url = nil
    end

  private
    # Tells the sheet every rolled idea's been pledged twice, bar the ones in `except` (idea => times pledged).
    def mark_taken(except:)
      taken = onboarding_rolled_ideas.index_with(2).merge(except).reject { |_, count| count.zero? }
      page.execute_script("document.querySelector('[data-controller~=onboarding]').dataset.onboardingTakenValue = arguments[0]", taken.to_json)
    end
end
