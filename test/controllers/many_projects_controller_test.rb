require "test_helper"

# Starting another game from + New game (in the app bar, and File > New), and moving between your games' tabs.
class ManyProjectsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:orpheus)
    @first = projects(:orpheus)
    sign_in_as(mock_hack_club_auth(uid: @user.hca_id, slack_id: "U0ORPHEUS"))
  end

  test "+ New game starts another, with your pace and when you build carried over" do
    get project_path
    assert_select ".app-bar__new-game[href=?]", new_project_path, text: "New game"
    assert_select ".app-bar__new-game-tip[role=tooltip]", /This one keeps going, and both add to one shop balance/
    assert_select "a.menu-bar__entry[href=?]", new_project_path, text: "Game"
    assert_select ".sheet-tabs__round-button[aria-label='Add sheet']", count: 0, text: nil # the one + is New game
    assert_select ".sheet-tab--project .sheet-tab__name", count: 1, text: @first.title # your game's tab is named for it

    get new_project_path
    assert_response :success
    assert_select ".app-bar__new-game", count: 0
    assert_select ".sheet-tab--new[aria-current=page]", "New game"
    assert_select "input[type=radio][name='project[tool]']", count: Project::TOOLS.size

    assert_difference -> { @user.projects.count } do
      post projects_path, params: { project: { tool: "figma", tool_name: "anything", idea: "a racing game" } }
    end
    assert_redirected_to project_path
    added = @user.projects.last
    assert_equal [ "figma", "Figma", "a racing game", @first.pace_minutes, @first.build_time, Date.current ],
                 added.values_at(:tool, :tool_name, :idea, :pace_minutes, :build_time, :signed_on)
    assert_equal added, @user.reload.project, "it's the one you're on now"

    follow_redirect!
    assert_select ".sheet-tab--project", count: 2
    assert_select ".sheet-tab--project[aria-current=page]", text: /A racing game in Figma/
  end

  test "under Other the tool is what you typed, and something missing sends the form back" do
    post projects_path, params: { project: { tool: "other", tool_name: "Google Slides", idea: "a maze" } }
    assert_equal "Google Slides", @user.projects.last.tool_name

    assert_no_difference -> { @user.projects.count } do
      post projects_path, params: { project: { tool: "figma", idea: "" } }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /Idea can't be blank/
  end

  test "a project's tab opens it, and someone else's isn't yours to open" do
    second = @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20,
                                    build_time: "evening", signed_on: Date.current)
    get open_project_path(@first)
    assert_redirected_to project_path
    assert_equal @first, @user.reload.project
    follow_redirect!
    assert_select ".sheet-tab--project[aria-current=page]", text: /#{@first.title}/
    assert_select ".sheet-tab--project[href=?]", open_project_path(second)
    assert_select "a.menu-bar__entry[href=?]", open_project_path(second), text: /#{second.title}/ # File > Open

    get open_project_path(projects(:ana))
    assert_response :not_found
    assert_equal @first, @user.reload.project
  end

  test "starting one is onboarding's sheet: the platform's tiles, then the game, with what carries over in A3" do
    get new_project_path
    assert_select ".onboarding-row[data-state=active] h2", "Pick your platform."
    assert_select ".onboarding-row__help strong", @first.title
    assert_select "label.onboarding-tool.new-game__tool input[type=radio][name='project[tool]']", count: Project::TOOLS.size
    assert_select "label.new-game__tool[data-tool=ssh] .onboarding-tool__tracker"
    assert_select ".onboarding-row[data-state=locked] .onboarding-row__name", "Game"
    assert_select ".new-game__carried .onboarding-row__value", /45 min a day, evenings · Miyoo Mini Plus in gray/
    assert_select ".app-bar__progress", "Step 1 of 2"

    # Sent back with something missing, the platform's folded into A1 and the game's open.
    post projects_path, params: { project: { tool: "figma", idea: "" } }
    assert_select ".onboarding-row[data-state=done] .onboarding-row__value", "Figma"
    assert_select ".onboarding-row[data-state=active] h2", "What's the game?"
  end

  test "a Hackatime project on another of your games is greyed out, saying which" do
    link_hackatime(@user)
    @first.update!(hackatime_projects: [ "rhythm-game" ])
    second = @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20,
                                    build_time: "evening", signed_on: Date.current)
    get open_project_path(second)
    follow_redirect!
    assert_select ".project__picker-option[data-taken] input[value=rhythm-game][disabled]"
    assert_select ".project__picker-option[data-taken] .project__picker-note", "on #{@first.title}"
    assert_select ".project__picker-option:not([data-taken]) input[value=dotfiles]:not([disabled])"
  end

  test "the leaderboard says which weeks are which, this round" do
    link_hackatime(@user)
    @first.update!(hackatime_projects: [ "rhythm-game" ], repo_later: true, buddy_skipped: true)
    get leaderboard_path
    assert_select ".leaderboard__footnote", /counting every game you've linked\. Week 1 is Dec 14 to 20, week 2 is Dec 21 to 27\./
  end

  test "the shop is one balance: every game's hours, the sum written out, and Clippy's way to another" do
    second = @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20,
                                    build_time: "evening", signed_on: Date.current)
    approve!(@first, 10)
    approve!(second, 4)
    get shop_path
    assert_select ".shop__stat-sum", "=10+4 · 2 games"
    assert_select ".shop__new-game[href=?]", new_project_path, text: /Start another game/
    assert_select "[data-shop-hours-value=?]", @user.reload.hours_logged.to_s

    second.ships.destroy_all
    get shop_path
    assert_select ".shop__stat-sum", count: 0 # one game approved: nothing to sum
  end

  test "the leaderboard has you once, with +1 for your other game" do
    link_hackatime(@user)
    @first.update!(hackatime_projects: [ "rhythm-game" ], repo_later: true, buddy_skipped: true)
    @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20,
                           build_time: "evening", signed_on: Date.current)
    get leaderboard_path
    assert_select ".leaderboard__more[title=?]", "1 more game", text: "+1"
  end

  test "the game tab you're on has a ▾ menu: rename, its tool, ship, and New game" do
    get project_path
    assert_select ".sheet-tab--project[aria-current=page] button[popovertarget=sheet-tab-menu]"
    assert_select "#sheet-tab-menu[popover]" do
      assert_select "a[href=?]", project_path(rename: 1), text: "Rename"
      assert_select "a[href=?]", project_path(edit: "tool"), text: "Change this game's tool"
      assert_select "a[href=?]", project_ship_path, text: "Ship"
      assert_select "a[href=?]", new_project_path, text: /New game/
      assert_select "[aria-disabled=true]", count: 2
    end

    get project_path(rename: 1)
    assert_select ".project__title-wrap[data-project-title-rename-value=true]"
  end

  private
    def approve!(project, hours)
      project.ships.create!(title: "Beat Sheet", description: "A rhythm game where every beat is a cell lighting up in time.",
                            repo_url: "https://example.com/repo", demo_url: "https://example.com/demo", hours:,
                            screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"),
                            screenshot_shows_game: true).tap { |ship| ship.update_columns(status: "approved") }
    end

    def sign_in_as(_auth)
      post "/auth/hackclub"
      follow_redirect!
    end
end
