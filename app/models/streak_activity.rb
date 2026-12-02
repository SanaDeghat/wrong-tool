# How long someone built on one streak day, from Hackatime. Only time on the Hackatime projects linked to their
# projects counts (and how much went on each of their projects is kept, in project_seconds, for its own hours), and a day counts towards the streak at DAILY_GOAL_SECONDS. Days run 2am to 2am in their timezone,
# so building past midnight still counts for the night before. (From Stardance's streaks.)
class StreakActivity < ApplicationRecord
  DAILY_GOAL_SECONDS = 20 * 60

  belongs_to :user

  validates :activity_date, presence: true, uniqueness: { scope: :user_id }
  validates :coded_seconds, numericality: { greater_than_or_equal_to: 0 }

  # A day saved without saying which project it went on (from before they could have a few), for someone with just
  # one, went on that one.
  before_save :put_on_their_only_project, if: -> { project_seconds.blank? && coded_seconds.positive? }

  scope :completed, -> { where(coded_seconds: DAILY_GOAL_SECONDS..) }
  scope :for_range, ->(range) { where(activity_date: range) }

  def completed?
    coded_seconds >= DAILY_GOAL_SECONDS
  end

  private def put_on_their_only_project
    projects = user.projects.to_a
    self.project_seconds = { projects.first.id.to_s => coded_seconds } if projects.one?
  end

  # How long went on one of their projects that day.
  def seconds_on(project)
    project_seconds.to_h[project.id.to_s].to_i
  end

  class << self
    # Rewrites every day since the day before the last sync (or since Hackatime time started counting) from
    # Hackatime's heartbeat spans, then the streak. A day (today or yesterday) that's just reached its 20 minutes
    # gets a cheer from Clippy (Nudge::Cheer): one cheer, for the latest such day, when a first sync finds both.
    # It's queued after the streak's rewards, so a reward's DM goes first and the cheer waits its hour. Nothing
    # happens without Hackatime linked and projects picked.
    def sync_for_user!(user)
      projects = user.projects.select(&:tracking?)
      return if projects.empty?

      today = streak_date_for(Time.current, user.timezone)
      synced_on = streak_date_for(user.streak_synced_at, user.timezone) - 1 if user.streak_synced_at
      start_date = [ synced_on || Program::HACKATIME_START, Program::HACKATIME_START ].max

      # Hackatime bounds spans by its own calendar days (midnight to midnight, its time), while streak days run 2am
      # to 2am in yours: so it's asked for a day either side, or tonight's building would be tomorrow by its clock
      # and left out until the next sync.
      # Each project asks for its own Hackatime projects, so its time stays its own (no Hackatime project is linked to
      # two of theirs: Project#hackatime_projects_not_on_another_of_yours).
      by_project = projects.to_h do |project|
        spans = Hackatime.heartbeat_spans(user, project.hackatime_projects, start_date: start_date - 1, end_date: today + 2)
        [ project.id.to_s, bucket_spans_by_streak_day(spans, user.timezone) ]
      end

      just_completed = []
      (start_date..today).each do |date|
        per_project = by_project.transform_values { |days| days.fetch(date, 0) }.select { |_, seconds| seconds.positive? }
        seconds = per_project.values.sum
        record = find_or_initialize_by(user_id: user.id, activity_date: date)
        next if record.persisted? && record.coded_seconds == seconds && record.project_seconds.to_h == per_project
        completed_before = record.persisted? && record.completed?
        record.update!(coded_seconds: seconds, project_seconds: per_project)
        just_completed << date if record.completed? && !completed_before && date >= today - 1
      end

      user.update_column(:streak_synced_at, Time.current)
      user.recalculate_streak!
      Nudge::Cheer.queue(user, just_completed.max) if just_completed.any?
    end

    def streak_date_for(time, timezone)
      (time.in_time_zone(timezone.presence || "UTC") - 2.hours).to_date
    end

    private
      # Seconds per streak day. A span across 2am is split between the two days.
      def bucket_spans_by_streak_day(spans, timezone)
        tz = timezone.presence || "UTC"
        buckets = Hash.new(0)

        spans.each do |span|
          duration = span["duration"].to_f
          next if duration <= 0

          start_local = Time.at(span["start_time"].to_f).in_time_zone(tz)
          end_local = Time.at(span["end_time"].to_f).in_time_zone(tz)

          if (start_local - 2.hours).to_date == (end_local - 2.hours).to_date
            buckets[(start_local - 2.hours).to_date] += duration.round
          else
            remaining = duration
            cursor = start_local

            while remaining > 0
              day = (cursor - 2.hours).to_date
              next_day = day + 1.day
              next_boundary = ActiveSupport::TimeZone[tz].local(next_day.year, next_day.month, next_day.day, 2, 0, 0)
              secs = [ next_boundary - cursor, remaining ].min
              buckets[day] += secs.round
              remaining -= secs
              cursor = next_boundary
            end
          end
        end

        buckets
      end
  end
end
