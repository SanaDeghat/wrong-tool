# Who can see the admin pages (like /admin/nudges): Kartikey (slack.kartikey_id), anyone whose Slack ID is in
# admin_slack_ids in Rails credentials, and the Slack IDs here (not secret, so they can live in the code, where who's
# an admin is plain to see). In development, anyone signed in.
ADMIN_SLACK_IDS = [
  "U0A3D9YPLQ4" # Sana Deghat, fulfillment
].freeze

Rails.application.config.x.admin_slack_ids =
  (Array(Rails.application.credentials.admin_slack_ids) + [ Rails.application.credentials.dig(:slack, :kartikey_id) ] + ADMIN_SLACK_IDS)
    .compact_blank.uniq
