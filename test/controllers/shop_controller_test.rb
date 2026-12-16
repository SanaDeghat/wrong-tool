require "test_helper"

class ShopControllerTest < ActionDispatch::IntegrationTest
  test "without a project it's the public shop: every console as it comes, nothing yours, and a way to start" do
    get shop_path
    assert_response :success
    assert_select ".shop__tile", Console::ALL.size
    assert_select ".shop__tile[data-yours]", 0
    assert_select "#shop-rg35xx[data-selected]"
    assert_select "#shop-rg28xx .shop__tile-cost", "10 hrs"
    assert_select ".shop__tile-tag", text: /\S/, count: 0
    assert_select ".shop__stat--logged .shop__stat-label", "CONSOLES"
    assert_select ".shop__stat--logged .shop__stat-value", Console::ALL.size.to_s
    assert_select ".shop__stat--ship .shop__stat-value", "2 hrs"
    assert_select "[data-controller=shop][data-shop-public-value=true][data-shop-start-url-value=?]", onboarding_path
    assert_select ".shop__say", /paid in hours of building/
    assert_select ".sheet-tab[aria-current=page]", /Shop/
    assert_select ".sheet-tabs__sum", 0
    assert_select "button", text: "Share my address", count: 0

    sign_in_as(mock_hack_club_auth)
    get shop_path
    assert_response :success
    assert_select "[data-controller=shop][data-shop-public-value=true]"

    patch shop_path, params: { project: { prize: "miyoo" } }
    assert_redirected_to onboarding_path, "picking still needs a project"
  end

  test "someone just looking says where it ships to, and the shelf comes back in that region's hours" do
    get shop_path
    assert_select ".shop__stat--region .shop__stat-label", "SHIPS TO"
    assert_select ".shop__region-select option[selected]", "United States"
    assert_select "#shop-rp5 .shop__tile-cost", "41 hrs"

    get shop_path, params: { region: "in" }
    assert_redirected_to shop_path
    follow_redirect!
    assert_select ".shop__region-select option[selected]", "India"
    assert_select "#shop-rp5 .shop__tile-cost", "40 hrs"
    assert_select "#shop-rg35xx .shop__tile-cost", "20 hrs", "the two we promised are 12 hours, and 20 in India"
    assert_select "#shop-giftcard .shop__tile-cost", "2 hrs", "a gift card's digital"
    assert_select "#shop-switch2[data-state=unavailable] .shop__tile-cost", "#N/A", "Nintendo has no store in India"
    assert_select "#shop-switch2 .shop__tile-tag", "doesn't ship there"

    get shop_path, params: { region: "mars" }
    assert_response :success
    assert_select ".shop__region-select option[selected]", "India", "not a region: nothing changes"
  end

  test "an admin can see the shop as if it shipped elsewhere, for the session; buying's still for their address" do
    admins, Rails.configuration.x.admin_slack_ids = Rails.configuration.x.admin_slack_ids, [ "U0ORPHEUS" ]
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))

    get shop_path, params: { as_region: "in" }
    assert_redirected_to shop_path
    get shop_path
    assert_select ".shop__stat--region .shop__stat-label", "SHIPS TO · ADMIN VIEW"
    assert_select "a.app-bar__staff-link[href=?]", admin_root_path, "Admin"
    assert_select ".shop__region-select option[selected]", "India"
    assert_select "#shop-switch2[data-state=unavailable] .shop__tile-cost", "#N/A", "as India sees it"
    assert_select "#shop-rogally[data-sale]"
    assert_equal "us", users(:orpheus).reload.region, "their own region's as it was"

    get shop_path, params: { as_region: "" }
    get shop_path
    assert_select ".shop__stat--region .shop__stat-label", "SHIPS TO"
    assert_select ".shop__region-select option[selected]", /United States/
    assert_select "#shop-switch2[data-state=unavailable]", 0
  ensure
    Rails.configuration.x.admin_slack_ids = admins
  end

  test "someone who isn't an admin can't pick where it ships" do
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    get shop_path, params: { as_region: "in" }
    assert_response :success
    assert_select ".shop__region-select", 0
    assert_select "#shop-switch2[data-state=unavailable]", 0
    assert_select ".app-bar__staff-link", 0
  end

  test "yours ships to your address's country, in its hours, and buying spends them" do
    india = { "street_address" => "1 MG Road", "locality" => "Bengaluru", "postal_code" => "560001", "country" => "IN" }
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS", address: india))
    get shop_path

    assert_select ".shop__stat--region .shop__stat-value", "India"
    assert_select ".shop__region-select", 0, "it's your address, not a pick"
    assert_select "#shop-rp5 .shop__tile-cost", "40 hrs"
    consoles = JSON.parse(css_select("[data-controller=shop]").first["data-shop-consoles-value"])
    assert_equal 40, consoles.find { |console| console["id"] == "rp5" }["hours"]["bag=no"]
    assert_equal [ true, false ], consoles.select { |console| %w[rp5 switch2].include?(console["id"]) }.map { |console| console["available"] }

    patch shop_path, params: { project: { prize: "rp5" } }, as: :json
    assert_equal 40, response.parsed_body["hours_needed"]

    # One whose store won't ship to India: an error cell on the shelf, and no picking it.
    get shop_path
    assert_select "#shop-steamdeck[data-state=unavailable] .shop__tile-tag", "doesn't ship to you"
    assert_select "#shop-steamdeck .shop__tile-na", "#N/A"
    assert_select "#shop-rp5 .shop__tile-na", 0
    patch shop_path, params: { project: { prize: "steamdeck" } }, as: :json
    assert_response :unprocessable_entity
    assert_equal "The Steam Deck OLED doesn't ship to India, so it isn't in the shop for you", response.parsed_body["error"]
    assert_equal "rp5", projects(:orpheus).reload.prize
  end

  test "the shop is a shelf of every console in hours, never prices, with yours flagged and Clippy at the counter" do
    users(:orpheus).update!(prize_color: "purple")
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    get shop_path

    assert_response :success
    assert_select ".shop__title-text", "Shop"
    assert_select ".shop__tile", Console::ALL.size
    assert_select ".shop__tile[data-yours][data-selected]", 1
    assert_select "#shop-miyoo[data-yours][data-state=locked] .shop__tile-button[aria-pressed=true]"
    assert_select "#shop-rg35xxsp:not([data-yours]) .shop__tile-button[aria-pressed=false]"
    # The two we promised first, then the rest by hours, three columns each from A4.
    assert_equal %w[rg35xx miyoo giftcard rg28xx v90s rg35xxsp miyooflip rg34xxsp rgdsplus rpclassic chromatic rpduolite rp5 rpflip2 pocket switch2 rogally ps5 steamdeck], css_select(".shop__tile").map { |tile| tile["data-console"] }
    assert_select ".shop__shelf-head", 0, "no headings over the shelf"
    assert_equal %w[A4 D4 H4 K4 N4 Q4 T4 W4 Z4 AC4 AF4 AI4 AL4 AO4 AR4 AU4 AX4 BA4 BD4], css_select("[data-controller=shop]").first["data-shop-consoles-value"].then { |json| JSON.parse(json).map { |console| console["cell"] } }, "a column of empty cells after the prizes"
    assert_select ".shop__tile[data-group=prize] + .shop__shelf-gap", "or swap for one of these"
    assert_select ".shop__title", "Shop"
    assert_select ".shop__keeper-label", "CLIPPY"
    assert_select ".shop__tile[data-group=prize]", 2
    assert_select ".formula-bar__name", "D4"
    assert_equal %w[D E F], css_select(".shop__column-header[data-selected]").map(&:text)
    assert_equal %w[4 5 6 7 8 9 10], css_select(".shop__row-header[data-selected]").map(&:text)
    assert_select "#shop-miyoo .shop__tile-cost", "12 hrs"
    assert_select "#shop-miyoo .shop__tile-tag", "12 to go"
    assert_select "#shop-rg35xx .shop__tile-cost", "12 hrs"
    assert_select "#shop-rg28xx .shop__tile-cost", "10 hrs"
    assert_select ".shop__stat--logged .shop__stat-value", "0 hrs"
    assert_select ".shop__stat--ship .shop__stat-value[data-tone=none]", "not yet"
    # The Customize panel starts on yours: the colour you picked, and the extras it comes with, in hours.
    assert_select "[data-shop-target=customizeName]", "Mini Plus"
    assert_select ".shop__variant", "Purple"
    assert_select ".shop__swatch[aria-pressed=true][data-color=purple]"
    assert_select ".shop__chip[aria-pressed=true][data-option=storage][data-choice='64']"
    assert_equal [ "included", "included" ], css_select(".shop__chip-more").map(&:text), "a card or none, as Miyoo sells it, and no bag"
    assert_select ".shop__customize-cost", "12 hrs"
    assert_select ".shop__say [data-shop-target=typed]", "link hackatime on your sheet and your hours will show up here."
    assert_select "a.shop__customize-value[href='https://lomiyoo.com/products/miyoo-mini-plus']", "Miyoo's store"
    assert_select ".sheet-tab[aria-current=page]", "Shop"
    assert_select ".sheet-tabs__sum", "Mini Plus · 12 hrs to go"
    assert_no_match(/\$\d/, css_select("main").to_s, "no prices anywhere on the sheet")
    assert_no_match(/\$\d|price/i, css_select("[data-controller=shop]").first["data-shop-consoles-value"], "the shelf's data is hours, not prices")
  end

  test "Clippy says where your hours are, and the shelf unlocks as they cover a tile" do
    link_hackatime(users(:orpheus))
    projects(:orpheus).update!(hackatime_projects: [ "rhythm-game" ])
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    with_hackatime_hours(10) do
      get shop_path
      assert_select ".shop__say [data-shop-target=typed]", "10 hours so far, 2 to go for the Mini Plus in gray."
      assert_select ".shop__stat--logged .shop__stat-value", "10 hrs"
      assert_select "#shop-rg28xx[data-state=unlocked] .shop__tile-tag", "ship first"
      assert_select "#shop-rg35xx[data-state=locked] .shop__tile-tag", "2 to go"
      assert_select ".formula-bar__content", /=PICK\("miyoo", "grey"\)\s+→\s+10 of 12 hrs/

      patch shop_path, params: { project: { prize: "rg28xx", prize_color: "black" } }
      follow_redirect!
      # With an emote on the end, as the picture Slack shows for it.
      assert_select ".shop__say [data-shop-target=typed]", "RG28XX in black transparent. your hours cover it, so ship your game and it's yours."
      assert_select ".shop__say img.emote[src='/emotes/yay.gif'][alt=':yay:']"
      assert_equal({ "yay" => "/emotes/yay.gif" }, JSON.parse(css_select("[data-controller=shop]").first["data-shop-emotes-value"]))
      assert_select "#shop-rg28xx[data-yours][data-state=unlocked] .shop__tile-tag", "ship first"
      assert_select ".shop__tile-na", 0, "nothing stamped across the tiles: it all ships to the US"
      assert_select ".sheet-tabs__sum", "RG28XX · hours in"
    end
  end

  test "picking a console, and a colour and extras on it, from the page or from the counter" do
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))

    patch shop_path, params: { project: { prize: "rg35xxsp", prize_color: "green" } }
    assert_redirected_to shop_path
    assert_equal [ "rg35xxsp", "green" ], projects(:orpheus).reload.values_at(:prize, :prize_color)
    follow_redirect!
    assert_select ".shop__say [data-shop-target=typed]", "RG35XX SP in green transparent. 15 hours to go."
    assert_select "#shop-rg35xxsp[data-yours][data-selected]"

    # From the counter: JSON back, with what Clippy says.
    patch shop_path, params: { project: { prize: "rg35xxsp", prize_color: "green", prize_options: { storage: "128", bag: "yes" } } }, as: :json
    assert_response :success
    state = response.parsed_body
    assert_equal({ "storage" => "128", "bag" => "yes" }, projects(:orpheus).reload.prize_options)
    assert_equal 114.88, projects(:orpheus).prize_price
    assert_equal "rg35xxsp", state["prize"]
    assert_equal "green", state["prize_color"]
    assert_equal({ "storage" => "128", "bag" => "yes" }, state["prize_options"])
    assert_equal 23, state["hours_needed"]
    assert_equal "RG35XX SP in green transparent. 23 hours to go.", state["says"]
    assert_equal "RG35XX SP · 23 hrs to go", state["sum"]
    assert_match(/=PICK\("rg35xxsp", "green"\)/, state["formula"])
    assert_nil state["price"], "no prices for the page"

    patch shop_path, params: { project: { prize: "rg35xxsp", prize_color: "black" } }
    assert_equal "black", projects(:orpheus).reload.prize_color

    # Changing console drops the colour unless the new one comes in it too.
    patch shop_path, params: { project: { prize: "rg34xxsp", prize_color: "silver" } }
    assert_equal [ "rg34xxsp", nil ], projects(:orpheus).reload.values_at(:prize, :prize_color)
    assert_equal "yellow", projects(:orpheus).console_color.id
  end

  test "a colour the console doesn't come in, or a console that isn't one, is sent back" do
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))

    patch shop_path, params: { project: { prize: "miyoo", prize_color: "plaid" } }
    assert_response :unprocessable_entity
    assert_select ".shop__say [data-shop-target=typed]", /Prize color isn't one the Mini Plus comes in/
    assert_nil projects(:orpheus).reload.prize_color

    patch shop_path, params: { project: { prize: "switch", prize_color: "grey" } }
    assert_response :unprocessable_entity
    assert_equal "miyoo", projects(:orpheus).reload.prize

    patch shop_path, params: { project: { prize: "miyoo", prize_options: { storage: "1tb" } } }, as: :json
    assert_response :unprocessable_entity
    assert_match(/Prize options include storage, which the Mini Plus doesn't offer/, response.parsed_body["error"])
    assert_equal({}, projects(:orpheus).reload.prize_options)
  end

  test "an approved ship's hours are spent like money: buy anything they cover, one of each, till they're gone" do
    approve_ship(hours: 25)
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))

    get shop_path
    assert_select ".shop__say [data-shop-target=typed]", "25 hours to spend. that covers the Mini Plus in gray, so it's yours to buy."
    assert_select "#shop-miyoo[data-state=ready] .shop__tile-tag", "ready"
    assert_select "#shop-rg35xxsp[data-state=ready] .shop__tile-tag", "ready", "15 hrs, and 25 to spend"
    assert_select "#shop-rp5[data-state=locked]"
    assert_select ".shop__stat--ship .shop__stat-label", "TO SPEND"
    assert_select ".shop__stat--ship .shop__stat-value[data-tone=done]", "25 hrs"
    assert_select ".sheet-tabs__sum", "Mini Plus · ready"
    assert_select "[data-controller=shop][data-shop-to-spend-value='25.0'][data-shop-orders-value='{}']"

    # Something that isn't your pick, as it's set up on its tile.
    post shop_order_path, params: { order: { prize: "rg35xxsp", prize_color: "green", prize_options: { storage: "64", bag: "no" } } }, as: :json
    assert_response :success
    assert_equal({ "prize" => "rg35xxsp", "order" => "waiting", "hours_to_spend" => 10.0, "hours_spent" => 15.0 }, response.parsed_body.except("sum", "formula"))
    assert_match(/=BUY\("rg35xxsp", "green"\)\s+→\s+10 hrs left/, response.parsed_body["formula"])
    assert_equal [ "green", 15 ], users(:orpheus).orders.sole.values_at(:prize_color, :hours)

    get shop_path
    assert_select "#shop-rg35xxsp[data-state=shipping] .shop__tile-tag", "in the queue"
    assert_select "#shop-rg28xx[data-state=ready]", 1, "10 hrs, and 10 left"
    assert_select "#shop-rpclassic[data-state=locked]", 1, "25 hrs, and 10 left"
    assert_select ".shop__stat--ship .shop__stat-value", "10 hrs"
    assert_select "[data-controller=shop][data-shop-orders-value=?]", { rg35xxsp: "waiting" }.to_json

    post shop_order_path, params: { order: { prize: "rg35xxsp" } }, as: :json
    assert_response :unprocessable_entity
    assert_equal "RG35XX SP is one you've bought already", response.parsed_body["error"]
    post shop_order_path, params: { order: { prize: "rp5" } }, as: :json
    assert_equal "That's 41 hours, and you've 10 approved to spend.", response.parsed_body["error"]

    # Your pick changes whenever: it's what you're working towards.
    patch shop_path, params: { project: { prize: "rg28xx", prize_color: "black" } }
    assert_equal "rg28xx", projects(:orpheus).reload.prize
    post shop_order_path, params: { order: { prize: "rg28xx", prize_color: "black" } }, as: :json
    assert_response :success
    get shop_path
    assert_select ".shop__say [data-shop-target=typed]", "your RG28XX in black transparent is bought. someone will order it soon."
    assert_select ".sheet-tabs__sum", "RG28XX · in the queue"

    users(:orpheus).orders.find_by(prize: "rg28xx").ordered!(by: users(:ana), tracking_url: "https://anbernic.com/orders/1")
    get shop_path
    assert_select "#shop-rg28xx .shop__tile-tag", "ordered"
  end

  test "without your address, buying asks for it first" do
    approve_ship(hours: 12)
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    users(:orpheus).update!(address: nil) # signed in before we asked
    get shop_path
    assert_select "[data-controller=shop][data-shop-needs-address-value=true]"
    assert_select "form[action='/auth/hackclub'][data-shop-target=addressForm] input[name=origin][value='/shop']"
    post shop_order_path, params: { order: { prize: "miyoo" } }, as: :json
    assert_response :unprocessable_entity
    assert_equal "We need your address to post it. Share it through Hack Club first.", response.parsed_body["error"]
  end

  test "approved hours that don't cover your pick can't buy it, and logged ones don't count till they're shipped" do
    approve_ship(hours: 8)
    link_hackatime(users(:orpheus))
    projects(:orpheus).update!(hackatime_projects: [ "rhythm-game" ])
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    with_hackatime_hours(14) do
      get shop_path
      assert_select ".shop__say [data-shop-target=typed]", "8 hours to spend. ship again so the rest count for the Mini Plus in gray."
      assert_select "#shop-miyoo[data-state=unlocked] .shop__tile-tag", "ship again"
      assert_select "#shop-giftcard[data-state=ready]", 1, "2 hrs, and 8 approved"

      post shop_order_path, params: { order: { prize: "miyoo" } }, as: :json
      assert_response :unprocessable_entity
      assert_equal "That's 12 hours, and you've 8 approved to spend.", response.parsed_body["error"]
      assert_empty users(:orpheus).orders
    end
  end

  test "a sold-out console says so on its tile, can't be picked, and Clippy asks you to pick another if it's yours" do
    sign_in_as(mock_hack_club_auth(uid: users(:orpheus).hca_id, slack_id: "U0ORPHEUS"))
    with_sold_out("miyoo") do
      get shop_path
      assert_select "#shop-miyoo[data-state=unavailable][data-sold-out][data-yours] .shop__tile-tag", "sold out"
      assert_select "#shop-miyoo .shop__tile-na", "SOLD OUT"
      assert_select "#shop-miyoo .shop__tile-cost", "#N/A"
      assert_select ".shop__say [data-shop-target=typed]", /\Athe Mini Plus is sold out right now, so pick another one for now\./
      miyoo = JSON.parse(css_select("[data-controller=shop]").first["data-shop-consoles-value"]).find { |console| console["id"] == "miyoo" }
      assert_equal [ false, true ], miyoo.values_at("available", "sold_out")

      patch shop_path, params: { project: { prize: "rg35xx" } }, as: :json
      assert_response :success
      patch shop_path, params: { project: { prize: "miyoo" } }, as: :json
      assert_response :unprocessable_entity
      assert_equal "The Mini Plus is sold out right now, so it isn't in the shop for you", response.parsed_body["error"]
    end

    get shop_path, params: {}
    assert_select "#shop-miyoo[data-state=unavailable]", 0, "back in stock"
  end

  private
    def approve_ship(hours:)
      projects(:orpheus).ships.create!(title: "Beat Sheet", description: "A rhythm game where every cell is a drum pad, built in Sheets.",
                                       repo_url: "https://github.com/orpheus/beat-sheet", demo_url: "https://beat.sheet", hours:,
                                       screenshot: fixture_file_upload("screenshot.png", "image/png"), screenshot_shows_game: true)
                         .tap { |ship| ship.update!(status: "approved") }
    end

    def sign_in_as(_auth)
      post "/auth/hackclub"
      follow_redirect!
    end
end
