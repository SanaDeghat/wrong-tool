require "test_helper"

# Clippy asking if you'd start a new game (with the button in what he says), the first round's hours staying yours,
# and the pencil beside your game's name.
class NewGameMomentsTest < ActionDispatch::IntegrationTest
  setup do
    @user, @project = users(:orpheus), projects(:orpheus)
    link_hackatime(@user)
    @project.update!(hackatime_projects: [ "rhythm-game" ], repo_later: true, buddy_skipped: true)
    mock_hack_club_auth(uid: @user.hca_id, slack_id: "U0ORPHEUS")
    post "/auth/hackclub"
    follow_redirect!
  end

  def ship!(status:, created_at: round_time(8))
    @project.ships.create!(title: "Beat Sheet", description: "A rhythm game where every beat is a cell lighting up in time.",
                           repo_url: "https://example.com/repo", demo_url: "https://example.com/demo", hours: 10,
                           screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"),
                           screenshot_shows_game: true).tap { |ship| ship.update_columns(status:, created_at:) }
  end

  test "back for the holidays with a game from the first round: Clippy asks, until you answer" do
    @project.update_columns(created_at: Time.utc(2026, 10, 7))
    travel_to(round_time(7)) do
      get project_path
      assert_select ".project__say--moment p", "Back for the holidays. Keep going on this one, or start a new game."
      assert_select ".project__say--moment a.project__say-new-game[href=?]", new_project_path(from: "relaunch"), text: /Start a new game/

      delete project_moment_path, params: { key: "relaunch" }
      assert_redirected_to project_path
      get project_path
      assert_select ".project__say--moment", count: 0
      assert_select ".project__say", "All set. 20 min today starts your streak."
    end
  end

  test "a ship in review asks, starting a game answers it, and then an approval asks again" do
    ship = ship!(status: "in_review")
    travel_to(round_time(9)) do
      get project_path
      assert_select ".project__say--moment p", "Shipped. While it's reviewed, you could start a new game."

      get new_project_path(from: "shipped:#{ship.id}")
      assert_includes @user.reload.new_game_prompts_seen, "shipped:#{ship.id}"
      get project_path
      assert_select ".project__say--moment", count: 0

      ship.update_columns(status: "approved")
      get project_path
      assert_select ".project__say--moment p", "Approved: 10 hrs in the shop. Another game gets you closer to the big stuff."
    end
  end

  test "no asking before the round, for a ship from the first round, or for something that isn't a moment" do
    @project.update_columns(created_at: Time.utc(2026, 10, 7))
    travel_to(round_time(1)) { get project_path } # Dec 2: the round hasn't started
    assert_select ".project__say--moment", count: 0

    ship!(status: "approved", created_at: Time.utc(2026, 10, 20))
    @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20, build_time: "evening", signed_on: Date.current)
    travel_to(round_time(7)) { get open_project_path(@project); follow_redirect! }
    assert_select ".project__say--moment", count: 0, text: nil # two games now, and that approval was October's

    delete project_moment_path, params: { key: "anything" }
    assert_equal [], @user.reload.new_game_prompts_seen
  end

  test "a first-round game's approved hours say they're safe; this round's are this game's" do
    @project.update_columns(created_at: Time.utc(2026, 10, 7))
    ship!(status: "approved", created_at: Time.utc(2026, 10, 20))
    get project_path
    assert_select ".project__kept", /Round 1: 10 hrs approved, safe in the shop/
    assert_select ".project__goal-label", text: /This game/

    @project.update_columns(created_at: round_time(7))
    get project_path
    assert_select ".project__kept", count: 0
  end

  test "the pencil has what changes this game, and nothing under the name does" do
    get project_path
    assert_select ".project__edit summary[aria-label='Edit this game']"
    assert_select ".project__edit-menu button.project__edit-item", "Rename"
    assert_select ".project__edit-menu a.project__edit-item[href=?]", project_path(edit: "tool"), text: "Change this game's tool"
    assert_select ".project__edit-menu a.project__edit-item[href=?]", shop_path, text: "Change your handheld"
    assert_select ".project__header-links", count: 0

    get project_path(edit: "tool")
    assert_select ".project__tools"
    assert_select ".project__header-links a[href=?]", project_path, text: "Never mind"
  end
end
