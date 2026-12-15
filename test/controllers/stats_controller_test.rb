require "test_helper"

class StatsControllerTest < ActionDispatch::IntegrationTest
  test "anyone can see wrong tool in numbers, exactly, with nobody named" do
    get stats_path

    assert_response :success
    assert_select "h1", "wrong tool in numbers"
    assert_select ".stats__tile", text: /Builders\s*2/
    assert_select ".stats__tile", text: /Hours shipped\s*0/
    assert_select ".stats__bars th", "Linked Hackatime"
    assert_select ".stats__column", Program::DATES.count * 2, "hours per day, and who's building per day"
    assert_select "#stats-growth h2", "Who's building each day"
    assert_no_match(/Orpheus|Ana\b|Lovelace|orph|pixelana/, response.body)
  end

  test "who's building each day, with the rest of wrong tool projected either way new builders come" do
    4.times do |index|
      user = User.create!(hca_id: "ident!daily#{index}", first_name: "Daily#{index}")
      (0..index).each { |ago| user.streak_activities.create!(activity_date: Program::DATES.begin + 6 - ago, coded_seconds: 6 * 60) }
    end

    travel_to Program::DATES.begin + 4 do
      get stats_path
      assert_select ".stats__toggle", 0
      assert_select ".leaderboard__note", /shows here from #{(Program::DATES.begin + 7).strftime("%b %-d")}/
    end

    travel_to Program::DATES.begin + 7 do
      get stats_path

      assert_select ".stats__tile", text: /Built yesterday.*4/m
      assert_select ".stats__legend li", text: "Current"
      assert_select ".stats__legend li", text: "New"
      assert_select ".stats__legend li", { text: "Resurrected", count: 0 }, "nobody's been away a month"
      assert_select ".stats__lines", 3
      assert_select ".stats__toggle-option--active", "Word of mouth"
      assert_select ".stats__levers tbody tr", minimum: 1

      get stats_path(signups: "flat")
      assert_select ".stats__toggle-option--active", "Flat"
    end
  end

  test "legacy has its own sheet, with nothing still to come" do
    user = User.create!(hca_id: "ident!legacy", first_name: "Legacy", created_at: Time.utc(2026, 10, 6))
    2.times { |day| user.streak_activities.create!(activity_date: Program::FIRST_ROUND.begin + day, coded_seconds: 3600) }

    get legacy_stats_path

    assert_response :success
    assert_select ".sheet-tab[aria-current=page]", "Legacy"
    assert_select ".sheet-tab[href='#{stats_path}']", "This round"
    assert_select ".stats__tile", text: /Hours built\s*2/
    assert_select ".stats__tile", text: /Most in a day\s*1/
    assert_select ".stats__tile", text: /Built yesterday|On a streak|Returning/, count: 0
    assert_select ".stats__column[data-future], .stats__column[data-so-far], .stats__toggle", 0
    assert_select "#stats-comeback", 0
  end
end
