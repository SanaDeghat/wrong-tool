namespace :relaunch do
  # One time, when the round opens: Clippy DMs everyone from the first round (User#returning?: YSWS eligible, with a
  # game from before this round) that wrong tool is back, with the welcome back bonus (Program::WELCOME_BACK). It's a
  # nudge like his others (Nudge, kind "program", arm "welcome_back"), so it has his mood line, a tracked button and
  # "stop these messages", and it's on record: running it again sends nothing to anyone who's had it. DRY_RUN=1 lists
  # who'd hear without sending.
  #
  #   bin/rails relaunch:welcome_back DRY_RUN=1
  #   bin/rails relaunch:welcome_back
  desc "DM everyone from the first round that wrong tool is back, with the welcome back bonus"
  task welcome_back: :environment do
    dry_run = ENV["DRY_RUN"].present?
    offer = Program::WELCOME_BACK
    had_it = Nudge.delivered.where(kind: "program", arm: "welcome_back").select(:user_id)
    owed = User.where(ysws_eligible: true).where.not(id: had_it).includes(:projects).order(:id).select(&:returning?)

    sent = owed.count do |user|
      project = user.projects.max_by(&:created_at)
      reachable = user.slack_id.present? && user.slack_muted_at.nil? && user.slack_dm_failed_at.nil?
      delivered = false
      if reachable && !dry_run
        nudge = user.nudges.new(kind: "program", arm: "welcome_back")
        nudge.deliver!(title: project.title.downcase_first, ends_on: Program::DATES.end.strftime("%b %-d").downcase,
                       build_hours: offer[:build_hours], bonus_by: offer[:by].strftime("%b %-d").downcase,
                       bonus_hours: offer[:bonus_hours])
        delivered = nudge.delivered
      end
      puts format("%-20s %-30s %s", user.public_name[0, 20], project.title[0, 30],
                  !reachable ? "skipped (not on Slack, or stopped Clippy)" : dry_run ? "would DM" : delivered ? "DMed" : "couldn't DM")
      dry_run ? reachable : delivered
    rescue => error
      Rails.error.report(error, context: { user_id: user.id })
      puts format("%-20s failed: %s", user.public_name[0, 20], error.message)
      false
    end

    puts
    puts "#{sent} of #{owed.size} #{dry_run ? "would be " : ""}DMed. " \
         "The bonus costs at most #{owed.size * offer[:bonus_hours]} hours (#{owed.size} × #{offer[:bonus_hours]})."
  end
end
