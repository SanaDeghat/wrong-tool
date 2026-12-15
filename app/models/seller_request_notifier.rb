# Telling people on Slack about asking for another seller (SellerRequest): the admins when someone asks (the link,
# and a button to decide), and Clippy's DM to them once it's decided, a plain line then how he feels, like
# ExtensionNotifier.
module SellerRequestNotifier
  # To each admin and shop staff (User.shop_slack_ids). Their real name's fine here: it's a DM to staff, not #wrong.
  ADMIN_DM = "%{name} found the %{console} at another seller, to save on customs:\n%{url}"

  DMS = {
    "offered" => "We checked your link for the %{console}. %{host} has its own rate, so from there it's %{hours} hours " \
                 "(%{shop_hours} from %{vendor}). Open the shop to take it or keep %{vendor}.\n" \
                 ":clippy-thinking: clippy is holding both options up. :blob_salute:",
    "approved" => "We checked your link for the %{console}. If it's your pick, it'll come from %{host}.\n" \
                  ":clippy-excited: clippy is doing a little dance. :dino-bbq:",
    "denied" => "We can't use %{host} for the %{console}, so it'll come from %{vendor}. You can send another link.\n" \
                ":clippy-hopeful: clippy is still rooting for you. :blob-wiggle:"
  }.freeze

  def self.requested(ask)
    user = ask.user
    text = format(ADMIN_DM, name: user.name.presence || user.public_name, console: ask.console.full, url: ask.url)
    User.shop_slack_ids.each do |slack_id|
      SlackMessageJob.perform_later(slack_id, text, link: [ "Decide on wrong tool", "#{Rails.configuration.x.app_url}/admin/seller_requests" ])
    end
  end

  # Noted as Clippy's latest DM as it's queued (User#slack_dmed!), so a nudge in the same hour holds off. Nothing if
  # they're not on Slack or stopped his messages.
  def self.decided(ask)
    user = ask.user
    return if user.slack_id.blank? || user.slack_muted_at.present?

    user.slack_dmed!
    hours = ->(value) { value.to_f.round(1).to_s.delete_suffix(".0") }
    text = format(DMS.fetch(ask.status), console: ask.console.full, host: ask.host, vendor: ask.console.vendor.name,
                  hours: hours.(ask.hours), shop_hours: hours.(ask.offered? ? ask.shop_hours : 0))
    label = ask.offered? ? "Take it or keep #{ask.console.vendor.name}" : "Open the shop"
    SlackMessageJob.perform_later(user.slack_id, text, link: [ label, "#{Rails.configuration.x.app_url}/shop" ])
  end
end
