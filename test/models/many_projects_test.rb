require "test_helper"

# Someone with more than one project: each counts its own Hackatime projects' hours and ships on its own, every one's
# approved hours add up to one balance in the shop, and the console they're working towards is theirs.
class ManyProjectsTest < ActiveSupport::TestCase
  setup do
    @user = users(:orpheus)
    @first = projects(:orpheus)
    link_hackatime(@user)
    @first.update!(hackatime_projects: [ "rhythm-game" ])
    @second = @user.projects.create!(tool: "figma", tool_name: "Figma", idea: "a platformer", pace_minutes: 60,
                                     build_time: "weekends", signed_on: Date.new(2026, 12, 5),
                                     hackatime_projects: [ "beat-sheet-art" ])
  end

  teardown { Hackatime.stubbed_spans = {} }

  test "each project counts its own hours, and the streak counts them all" do
    Hackatime.stubbed_spans = { "1001" => [
      hackatime_span(Time.utc(2026, 10, 6, 15), 90).merge("project" => "rhythm-game"),
      hackatime_span(Time.utc(2026, 10, 6, 18), 30).merge("project" => "beat-sheet-art"),
      hackatime_span(Time.utc(2026, 10, 6, 20), 60).merge("project" => "dotfiles") # linked to neither
    ] }
    travel_to(Time.utc(2026, 10, 7, 12)) { StreakActivity.sync_for_user!(@user) }

    assert_equal 1.5, @first.reload.hours_logged
    assert_equal 0.5, @second.reload.hours_logged
    assert_equal 2.0, @user.reload.hours_logged
    day = @user.streak_activities.find_by(activity_date: Date.new(2026, 10, 6))
    assert_equal 120 * 60, day.coded_seconds
    assert_equal({ @first.id.to_s => 90 * 60, @second.id.to_s => 30 * 60 }, day.project_seconds)
  end

  test "a Hackatime project can only count towards one of your projects" do
    @second.hackatime_projects = [ "rhythm-game", "beat-sheet-art" ]
    assert_not @second.valid?
    assert_equal [ "Hackatime projects rhythm-game is linked to another of your projects" ], @second.errors.full_messages

    other = projects(:ana)
    other.hackatime_projects = [ "rhythm-game" ]
    assert other.valid?, "someone else's can have the same name"
  end

  test "every project's approved hours add up to one balance, and a console is bought from all of it" do
    approve(@first, hours: 12)
    approve(@first, hours: 20) # a later ship counts every hour up to it, so the project's is its most
    approve(@second, hours: 25)
    assert_equal 20, @first.hours_approved
    assert_equal 45, @user.hours_approved

    order = @user.orders.create!(prize: "rpflip2", project: @second)
    assert_equal order.hours, @user.hours_spent
    assert_equal 45 - order.hours, @user.hours_to_spend
    assert_equal @user.hours_to_spend, @first.reload.hours_to_spend, "the same balance from either project"
  end

  test "the console you're working towards is yours, whichever project you're on" do
    @user.update!(prize: "rg35xxsp", prize_color: "green")
    assert_equal "rg35xxsp", @first.reload.prize
    assert_equal "green", @second.reload.console_color.id
  end

  test "the project you're on is the one you last opened, or your newest" do
    @user.update_column(:current_project_id, nil)
    assert_equal @second, @user.reload.project
    @user.switch_to!(@first)
    assert_equal @first, @user.reload.project
  end

  test "the leaderboard has you once, as the project you're on" do
    @user.switch_to!(@first)
    places = Leaderboard.places(projects: Project.includes(:user)).select { |place| place.user == @user }
    assert_equal [ @first ], places.map(&:project)
    assert_equal @first, Leaderboard.place_of(@second).project
  end

  private
    def approve(project, hours:)
      project.ships.create!(title: "Game", description: "A game made in the wrong tool, for the test of it.",
                            repo_url: "https://github.com/orpheus/game-#{project.id}-#{hours}", demo_url: "https://game.example/#{hours}",
                            hours:, screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"),
                            screenshot_shows_game: true).tap { |ship| ship.update!(status: "approved") }
    end
end
