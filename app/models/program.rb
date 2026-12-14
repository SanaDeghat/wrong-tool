# wrong tool itself: when it runs, and how hours turn into a handheld (the rates are in Shop).
module Program
  # The first round: Oct 6, for three weeks (two, and then a week more), with last call to ship through Nov 5.
  FIRST_ROUND = Date.new(2026, 10, 6)..Date.new(2026, 10, 27)
  # The round that's on: wrong tool's back for the holidays, through the end of February. Everyone can ship again,
  # another project or more of the one they had, and hours since the first round started (HACKATIME_START) still count.
  DATES = Date.new(2026, 12, 14)..Date.new(2027, 2, 28)
  # Welcome back: anyone from the first round (User#returning?) who builds this many hours on a game this round and
  # ships it by this day gets bonus hours to spend in the shop, once (User::Shopper#welcome_back_hours). Flat and
  # one-time, so the most it can cost is everyone from the first round times the bonus. Clippy tells them, once
  # (bin/rails relaunch:welcome_back).
  WELCOME_BACK = { build_hours: 10, by: Date.new(2027, 1, 10), bonus_hours: 2 }.freeze
  # What an extension (Extension) was: this many days past the old last day. wrong tool itself runs that long now, so
  # one moves nothing, and nobody can ask (Project#extension_requestable?).
  EXTENSION_DAYS = 7
  # Ship stays open this many days past the deadline, quietly: nobody's told, and the site keeps saying the deadline.
  SHIP_GRACE_DAYS = 2
  # Last call, after it all closed: anyone who never shipped can still ship through this day (Project#ship_cutoff), and
  # ships:last_call DMs them to.
  LAST_CALL_THROUGH = Date.new(2026, 11, 5)
  # The first hours pay more (Shop::FIRST_RATE an hour; Shop::RATE after), and the stats count who's past them.
  HOURS_PER_REWARD = 10
  # Hackatime time from this day on counts: only projects worked on since then can be linked.
  HACKATIME_START = Date.new(2026, 10, 6)
  # What a milestone of logged hours gets you, besides dollars (Shop): the console itself sits wherever its price
  # does on your track (ProjectsHelper#project_milestones).
  MILESTONES = { 5 => "shoutout" }.freeze
  # The round's weeks, for weekly hours and pair weeks: seven days each from the day it starts, the last to its end.
  WEEKS = DATES.step(7).map { |start| start..[ start + 6, DATES.end ].min }.freeze
  # wrong tool's Slack channels: #wrong, for shoutouts, and everyone's added to both when they first sign in.
  SLACK_CHANNEL_ID = "C0C5UHLAAP5"
  SLACK_CHANNEL_IDS = [ SLACK_CHANNEL_ID, "C0C60KQ0XLJ" ].freeze
  # We play everyone's game live on stream, at 7pm. The first round's was Oct 8; there isn't one set for this round,
  # so it shows nowhere until there is (Program.play_party).
  PLAY_PARTY_ON = nil

  # The play party, while it's still to come.
  def self.play_party(today = Date.current)
    PLAY_PARTY_ON if PLAY_PARTY_ON && PLAY_PARTY_ON >= today
  end

  # The program week a day's in, or nil outside the program.
  def self.week_of(date)
    WEEKS.find { |week| week.cover?(date) }
  end
end
