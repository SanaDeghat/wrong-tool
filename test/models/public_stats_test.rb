require "test_helper"

class PublicStatsTest < ActiveSupport::TestCase
  # More builders on Figma.
  def add_builders(count = 3, tool: "figma", hours: 2)
    count.times.map do |index|
      user = User.create!(hca_id: "ident!builder#{index}", first_name: "Builder#{index}", current_streak: index + 1,
                          hackatime_uid: "90#{index}", hackatime_access_token: "token")
      user.projects.create!(tool:, tool_name: tool.capitalize, idea: "a game", pace_minutes: 45,
                           build_time: "evening", signed_on: Program::DATES.begin, hackatime_projects: [ "game" ])
      user.streak_activities.create!(activity_date: Program::DATES.begin, coded_seconds: hours * 3600)
      user
    end
  end

  test "exact numbers, even small ones" do
    travel_to Program::DATES.begin + 1 do
      stats = PublicStats.new.to_h

      assert_equal 2, stats[:totals][:builders], "the two projects in the fixtures"
      assert_equal 0.0, stats[:totals][:hours]
      assert_equal [ 2, 2 ], stats[:funnel].first(2).map { |step| step[:count] }
      assert_equal 1.0, stats[:funnel].first[:share]
      assert_equal 1, stats[:tools].find { |tool| tool[:label] == "Figma" }[:builders]
      assert_nil stats[:streaks][:longest], "nobody's on a streak"
    end
  end

  test "the totals, the funnel, the days, the tools and the streaks" do
    add_builders(3, hours: 6)

    travel_to Program::DATES.begin + 1 do
      stats = PublicStats.new.to_h

      assert_equal 5, stats[:totals][:builders]
      assert_equal 18.0, stats[:totals][:hours]
      assert_equal 0.0, stats[:totals][:shipped_hours]
      assert_equal [ 5, 5, 3, 3, 3, 3, 0, 0 ], stats[:funnel].map { |step| step[:count] }
      assert_in_delta 0.6, stats[:funnel][2][:share]

      first_day = stats[:daily].first
      assert_equal [ 18.0, 3 ], first_day.values_at(:hours, :builders)
      assert stats[:daily].last[:future]

      figma = stats[:tools].find { |tool| tool[:label] == "Figma" }
      assert_equal [ 4, 18.0 ], figma.values_at(:builders, :hours), "ana's fixture project is Figma too"
      assert_equal 1, stats[:tools].find { |tool| tool[:label] == "Spreadsheets" }[:builders]

      assert_equal [ 3, 3 ], stats[:streaks].values_at(:on_streak, :longest)
    end
  end

  test "hours shipped are the hours on each shipped project's newest ship, as they were when it shipped" do
    ship = ->(project, hours) do
      project.ships.create!(title: "A game", description: "A game that's at least forty characters of description long.",
                            repo_url: "https://example.com/repo", demo_url: "https://example.com/demo", hours:,
                            screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"), screenshot_shows_game: true)
    end
    ship.(projects(:orpheus), 4.5).update!(status: "rejected")
    ship.(projects(:orpheus), 6)
    ship.(projects(:ana), 2.25)

    stats = PublicStats.new.to_h
    assert_equal 2, stats[:totals][:shipped]
    assert_equal 8.3, stats[:totals][:shipped_hours]
  end

  test "legacy is everything before this round, and this round starts from nothing" do
    back, gone = first_rounders("back", "gone")
    [ 6, 7, 8 ].each { |day| build(back, Date.new(2026, 10, day), 2) }
    build(gone, Program::DATES.begin - 1, 1)
    build(back, Program::DATES.begin, 5)
    ship(back.projects.first, 6, at: Time.utc(2026, 10, 20))
    ship(back.projects.first, 11, at: Program::DATES.begin.noon)

    travel_to Program::DATES.begin + 1 do
      legacy, current = PublicStats.new("legacy").to_h, PublicStats.new.to_h

      assert_equal [ 2, 7.0, 1, 6.0 ], legacy[:totals].values_at(:builders, :hours, :shipped, :shipped_hours)
      assert_equal [ 3, 1, 5.0, 1, 5.0 ], current[:totals].values_at(:builders, :returning, :hours, :shipped, :shipped_hours),
                   "a game shipped again only adds its new hours"

      assert_equal [ 2, 2, 0, 0, 2, 1, 0, 1 ], legacy[:funnel].map { |step| step[:count] }
      assert_equal 2, current[:funnel].first[:count], "only the fixtures' two signed in this round"
      assert_equal [ 2, 1, 1, 0, 1 ], current[:comeback].map { |step| step[:count] }
      assert_nil legacy[:comeback]

      assert_equal [ Date.new(2026, 10, 6), Program::DATES.begin - 1 ], legacy[:daily].values_at(0, -1).map { |day| day[:date] }
      assert_equal 7.0, legacy[:daily].sum { |day| day[:hours] }
      assert_equal 7.0, legacy[:tools].sum { |tool| tool[:hours] }
      assert_equal 5.0, current[:tools].sum { |tool| tool[:hours] }
      assert_equal [ 3, 0 ], legacy[:streaks].values_at(:longest, :week_or_more)
    end
  end

  private
    def first_rounders(*names)
      names.map do |name|
        user = User.create!(hca_id: "ident!#{name}", first_name: name, created_at: Time.utc(2026, 10, 6))
        user.projects.create!(tool: "email", tool_name: "Email", idea: "a game", pace_minutes: 45, build_time: "evening",
                              signed_on: Date.new(2026, 10, 6), created_at: Time.utc(2026, 10, 6))
        user.reload
      end
    end

    def build(user, date, hours)
      user.streak_activities.create!(activity_date: date, coded_seconds: hours * 3600)
    end

    def ship(project, hours, at:)
      project.ships.create!(title: "A game", description: "A game that's at least forty characters of description long.",
                            repo_url: "https://example.com/repo", demo_url: "https://example.com/demo", hours:, created_at: at,
                            screenshot: Rack::Test::UploadedFile.new(file_fixture("screenshot.png"), "image/png"), screenshot_shows_game: true)
    end
end
