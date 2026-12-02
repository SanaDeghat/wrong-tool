# Every streak, refreshed from Hackatime, hourly: so Clippy's cheers (Nudge::Cheer) go out within the hour of
# someone's 20 minutes, and ones that broke overnight show it even if nobody's looked.
class StreakSweepJob < ApplicationJob
  def perform
    User.where(id: Project.select(:user_id)).where.not(hackatime_uid: nil).find_each do |user|
      StreakSyncJob.perform_later(user.id) if user.tracking?
    end
  end
end
