# Asking for a console from another seller (SellerRequest), from the shop's counter: a link to the listing. The
# admins hear on Slack and decide on /admin/seller_requests. JSON back, with the ask as the shop shows it.
class SellerRequestsController < ApplicationController
  before_action :require_project

  def create
    ask = current_user.seller_requests.build(seller_request_params.merge(project: @project))
    if ask.save
      SellerRequestNotifier.requested(ask)
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "seller_requested",
        properties: { prize: ask.prize, host: ask.host }
      ) if Rails.configuration.x.posthog_configured
      PosthogLog.info("seller_requested")

      render json: helpers.shop_ask_data(ask)
    else
      render json: { error: ask.problem }, status: :unprocessable_entity
    end
  end

  # Their yes or no to the hours an admin offered from that seller (SellerRequest#respond!), from the shop's offer
  # card. Back to the shop, with Clippy saying what happened.
  def update
    ask = current_user.seller_requests.find(params[:id])
    accept = params[:answer] == "accept"
    flash[:shop_say] = if !ask.respond!(accept) then "that one's been answered already."
    elsif accept then "done. the #{ask.console.name} is #{helpers.project_hours(ask.hours)} hours from #{ask.host} now. :yay:"
    else "ok, the #{ask.console.name} stays with #{ask.console.vendor.name}. you can send another link any time."
    end
    redirect_to shop_path
  end

  private
    def require_project
      @project = current_user&.project
      head :not_found unless @project
    end

    def seller_request_params
      params.expect(seller_request: [ :prize, :url ])
    end
end
