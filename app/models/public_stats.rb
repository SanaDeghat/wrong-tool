# The numbers on the public stats page (/stats), for one round at a time: the one that's on, or legacy, which is
# everything before it (the first round and the weeks after), so the two add up to all of wrong tool. Exact totals
# across everyone, and no names. Hours are from
# everyone's synced streak days (StreakActivity), so they lag Hackatime a little. Who's building each day, by state,
# is Growth's.
class PublicStats
  CACHE_FOR = 10.minutes

  TOOL_LABELS = { "spreadsheet" => "Spreadsheets", "figma" => "Figma", "email" => "Email", "ssh" => "SSH",
                  "shaders" => "Shaders", "other" => "Something else" }.freeze
  # Streak lengths, grouped.
  STREAK_GROUPS = { "1 day" => 1..1, "2 days" => 2..2, "3–4" => 3..4, "5–6" => 5..6, "7–9" => 7..9, "10+" => 10.. }.freeze

  ROUNDS = { "current" => Program::DATES, "legacy" => Program::HACKATIME_START..(Program::DATES.begin - 1) }.freeze

  def self.cached(round = "current")
    Rails.cache.fetch("public_stats/v5/#{round}", expires_in: CACHE_FOR) { new(round).to_h }
  end

  def initialize(round = "current")
    @round = round
    @dates = ROUNDS.fetch(round)
  end

  def to_h
    { round: @round, dates: @dates, generated_at: Time.current, day: program_day, days: @dates.count, totals:, funnel:,
      comeback: (comeback unless legacy?), daily:, growth: growth.to_h, tools:, streaks: legacy? ? longest_streaks : streaks }
  end

  private
    def legacy? = @round == "legacy"

    # When something was made, for it to be this round's. Signing up opened before the first round's first day.
    def made
      legacy? ? (..@dates.end.end_of_day) : (@dates.begin.beginning_of_day..)
    end

    def program_day
      (Date.current - @dates.begin).to_i + 1
    end

    def growth
      Growth.new(today: [ Date.current, @dates.end + 1 ].min, dates: @dates)
    end

    def activities = StreakActivity.where(activity_date: @dates)
    def ships = Ship.where(created_at: made)

    # Seconds built per person this round.
    def seconds_by_user
      @seconds_by_user ||= activities.where(coded_seconds: 1..).group(:user_id).sum(:coded_seconds)
    end

    def users_with_hours(hours, among:) = among.count { |id| seconds_by_user.fetch(id, 0) >= hours * 3600 }

    # Everyone who started a game this round, or built on one they had.
    def builder_ids
      @builder_ids ||= Project.where(created_at: made).distinct.pluck(:user_id) | seconds_by_user.keys
    end

    # Everyone with a game from before this round.
    def first_round_ids
      @first_round_ids ||= Project.where(created_at: ...@dates.begin.beginning_of_day).distinct.pluck(:user_id)
    end

    def totals
      {
        builders: builder_ids.size,
        returning: (builder_ids & first_round_ids).size,
        hours: (seconds_by_user.values.sum / 3600.0).round(1),
        shipped: ships.distinct.count(:project_id),
        shipped_hours:,
        prizes: Order.where(created_at: made).count
      }
    end

    # Each shipped game's hours on its newest ship. A ship counts every hour on the game so far (Ship#hours), so one that
    # also shipped in the first round only adds what's new since.
    def shipped_hours
      hours = ships.latest_per_project.pluck(:project_id, :hours).to_h
      before = legacy? ? {} : Ship.where(created_at: ...made.begin).latest_per_project.pluck(:project_id, :hours).to_h
      hours.sum { |project_id, total| [ total - before.fetch(project_id, 0), 0 ].max }.to_f.round(1)
    end

    # Signed in to shipped, each step with how many got there, for everyone who first signed in this round. Nothing dates
    # linking Hackatime, so those two steps are as they are now.
    def funnel
      people = User.where(created_at: made)
      ids = people.ids
      linked = people.joins(:projects).distinct.where.not(hackatime_uid: nil).where.not(hackatime_access_token: nil)
      steps(
        "Signed in" => ids.size,
        "Pledged" => Project.where(user_id: ids, created_at: made).distinct.count(:user_id),
        "Linked Hackatime" => linked.count,
        "Picked their Hackatime project" => linked.where("json_array_length(projects.hackatime_projects) > 0").count,
        "Built their first 20 minutes" => activities.completed.where(user_id: ids).distinct.count(:user_id),
        "Reached #{Program::HOURS_PER_REWARD / 2} hours" => users_with_hours(Program::HOURS_PER_REWARD / 2.0, among: ids),
        "Reached #{Program::HOURS_PER_REWARD} hours" => users_with_hours(Program::HOURS_PER_REWARD, among: ids),
        "Shipped" => shippers(ids)
      )
    end

    # The same for everyone who had a game before this round: who's come back to build, and how far they've got in it.
    def comeback
      steps(
        "Here for the first round" => first_round_ids.size,
        "Built again" => (first_round_ids & seconds_by_user.keys).size,
        "Reached #{Program::HOURS_PER_REWARD / 2} new hours" => users_with_hours(Program::HOURS_PER_REWARD / 2.0, among: first_round_ids),
        "Reached #{Program::HOURS_PER_REWARD} new hours" => users_with_hours(Program::HOURS_PER_REWARD, among: first_round_ids),
        "Shipped this round" => shippers(first_round_ids)
      )
    end

    def shippers(ids) = ships.joins(:project).where(projects: { user_id: ids }).distinct.count("projects.user_id")

    def steps(counts)
      first = counts.values.first
      counts.map { |label, count| { label:, count:, share: (count.fdiv(first) if first.positive?) } }
    end

    # Hours built each day of the round, by everyone who built that day.
    def daily
      days = activities.where(coded_seconds: 1..).group(:activity_date)
                       .pluck(:activity_date, Arel.sql("SUM(coded_seconds)"), Arel.sql("COUNT(DISTINCT user_id)"))
                       .to_h { |date, seconds, builders| [ date, [ seconds, builders ] ] }
      @dates.map do |date|
        seconds, builders = days.fetch(date, [ 0, 0 ])
        { date:, future: date > Date.current, builders:, hours: (seconds / 3600.0).round(1) }
      end
    end

    # How many people are building in each wrong tool (on a game started or worked on this round), and how long they've
    # built. Each project's own time (StreakActivity#project_seconds), so someone on two tools counts towards each.
    def tools
      seconds = activities.joins("CROSS JOIN LATERAL json_each_text(streak_activities.project_seconds) AS spent(project_id, seconds)")
                          .group("spent.project_id::bigint").sum("spent.seconds::integer")
      projects = Project.where(created_at: made).or(Project.where(id: seconds.keys)).pluck(:id, :tool, :user_id)
      TOOL_LABELS.map do |tool, label|
        on_it = projects.select { |_, used, _| used == tool }
        { label:, builders: on_it.map(&:last).uniq.size, hours: (on_it.sum { |id, _, _| seconds.fetch(id, 0) } / 3600.0).round(1) }
      end
    end

    # Streaks as they stand, and the pairs made this round.
    def streaks
      lengths = User.where(current_streak: 1..).pluck(:current_streak)
      { on_streak: lengths.size, **streak_groups(lengths) }
    end

    # Once a round's over: everyone's longest run of 20-minute days in it. A day someone skipped ends the run here.
    def longest_streaks
      days = activities.completed.order(:activity_date).pluck(:user_id, :activity_date).group_by(&:first)
      lengths = days.values.map { |rows| rows.map(&:last).slice_when { |before, after| after != before + 1 }.map(&:size).max }
      { week_or_more: lengths.count { |length| length >= 7 }, **streak_groups(lengths) }
    end

    def streak_groups(lengths)
      {
        longest: lengths.max,
        pairs: Pair.where(created_at: made).count,
        groups: STREAK_GROUPS.map { |label, range| { label:, people: lengths.count { |days| range.cover?(days) } } }
      }
    end
end
