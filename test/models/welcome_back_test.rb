require "test_helper"

# The welcome back bonus (Program::WELCOME_BACK) and the one DM that offers it (bin/rails relaunch:welcome_back).
class WelcomeBackTest < ActiveSupport::TestCase
  SlackMessage = Struct.new(:channel, :ts)

  setup do
    @user = users(:orpheus)
    @project = projects(:orpheus)
    @project.update_columns(created_at: Time.utc(2026, 10, 6)) # here for the first round
    @sent = []
    sent = @sent
    @dm = SlackBot.method(:dm)
    SlackBot.define_singleton_method(:dm) { |slack_id, text:, blocks:| sent << [ slack_id, text ] && SlackMessage.new("D0", "1.0") }
  end

  teardown { SlackBot.define_singleton_method(:dm, @dm) }

  test "from the first round means YSWS eligible, with a game from before this round" do
    assert @user.returning?
    assert_not users(:ana).returning?, "ana's game is from this round"

    @user.update!(ysws_eligible: false)
    assert_not @user.returning?
  end

  test "10 hours built this round, shipped by Jan 10 and approved, is 2 more hours to spend, once" do
    build(10, on: Program::DATES.begin + 3)
    ship = ship_on(Time.utc(2027, 1, 10, 20), hours: 10)
    assert_equal 0, @user.reload.welcome_back_hours, "not until it's approved"

    ship.update!(status: "approved")
    assert_equal 2, @user.reload.welcome_back_hours
    assert_equal 12, @user.hours_to_spend, "10 approved and 2 bonus"
    assert_equal "=10+2 · 1 game + welcome back bonus", ApplicationController.helpers.shop_games_sum(@user), "under TO SPEND in the shop"

    ship_on(Time.utc(2027, 1, 9, 20), hours: 10).update!(status: "approved")
    assert_equal 2, @user.reload.welcome_back_hours, "once, however many ships get there"
  end

  test "hours from the first round, too few this round, or a ship after Jan 10 earn nothing" do
    build(12, on: Date.new(2026, 10, 20))
    build(9.5, on: Program::DATES.begin + 3)
    ship_on(Time.utc(2027, 1, 5, 12), hours: 21.5).update!(status: "approved")
    assert_equal 0, @user.reload.welcome_back_hours, "9.5 hours this round, whatever came before"

    build(1, on: Date.new(2027, 1, 11))
    ship_on(Time.utc(2027, 1, 11, 12), hours: 22.5).update!(status: "approved")
    assert_equal 0, @user.reload.welcome_back_hours, "shipped a day late"
    assert_equal 22.5, @user.hours_to_spend
  end

  test "someone new this round gets no bonus" do
    @project.update_columns(created_at: Program::DATES.begin.in_time_zone("UTC") + 1.hour)
    build(10, on: Program::DATES.begin + 3)
    ship_on(Time.utc(2027, 1, 5, 12), hours: 10).update!(status: "approved")
    assert_equal 0, @user.reload.welcome_back_hours
  end

  test "the DM goes once to everyone from the first round Clippy can reach, and a dry run sends nothing" do
    require "rake"
    Rails.application.load_tasks unless Rake::Task.task_defined?("relaunch:welcome_back")

    out, = with_env("DRY_RUN" => "1") { capture_io { Rake::Task["relaunch:welcome_back"].execute } }
    assert_empty @sent
    assert_match(/would DM/, out)
    assert_match(/1 of 1 would be DMed\. The bonus costs at most 2 hours \(1 × 2\)\./, out)

    out, = capture_io { Rake::Task["relaunch:welcome_back"].execute }
    assert_equal [ "U0ORPHEUS" ], @sent.map(&:first), "ana's new this round"
    assert_equal "wrong tool is back, through feb 28. keep going on a rhythm game in Spreadsheet, or start another game. your hours still count.\n" \
                 "build 10 hours on a game and ship it by jan 10, and you get 2 bonus hours to spend in the shop.", @sent.sole.second
    nudge = @user.nudges.sole
    assert_equal [ "program", "welcome_back", "hopeful", true ], [ nudge.kind, nudge.arm, nudge.mood, nudge.delivered ]
    assert_match(/\A:clippy-hopeful: clippy /, nudge.mood_text)
    assert_match(/1 of 1 DMed\./, out)

    capture_io { Rake::Task["relaunch:welcome_back"].execute }
    assert_equal 1, @sent.size, "nobody hears twice"

    @user.nudges.delete_all
    @user.update!(slack_muted_at: Time.current)
    out, = capture_io { Rake::Task["relaunch:welcome_back"].execute }
    assert_equal 1, @sent.size, "stopped Clippy's messages"
    assert_match(/skipped/, out)
  end

  private
    def with_env(vars)
      originals = vars.keys.index_with { |key| ENV[key] }
      vars.each { |key, value| ENV[key] = value }
      yield
    ensure
      originals.each { |key, value| ENV[key] = value }
    end

    def build(hours, on:)
      @user.streak_activities.create!(activity_date: on, coded_seconds: hours * 3600, project_seconds: { @project.id.to_s => hours * 3600 })
    end

    def ship_on(time, hours:)
      travel_to(time) do
        @project.ships.create!(title: "Beat Sheet", description: "A rhythm game where every beat is a cell lighting up in time.",
                               repo_url: "https://github.com/orpheus/beat-sheet", demo_url: "https://example.com/beat",
                               hours:, screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"),
                               screenshot_shows_game: true)
      end
    end
end
