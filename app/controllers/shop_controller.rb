# The shop: every console your hours can buy (Console::ALL, priced by Shop), as a sheet with Clippy at the counter.
# Changing which one's yours (what you're working towards), its colour and its extras, any time; buying is Order.
# Anyone can look: without a project it's the public shop, every console as it comes, to browse and try colours on.
class ShopController < ApplicationController
  before_action :require_project, except: :show
  before_action :admin_region, only: %i[show update]

  # Your hours, as of the last sync (a sync's queued if it's time); or, without a project, the public shop.
  def show
    @project = current_user&.project
    # Someone just looking says where it'd ship to (SHIPS TO): kept in a cookie, and the shelf comes back in its hours.
    if @project.nil? && Region.valid?(params[:region])
      cookies[:region] = { value: params[:region], expires: 1.year }
      return redirect_to shop_path
    end
    current_user.sync_streak_if_stale! if @project
  end

  # Picking a console, or a colour or extra on the one you have (yours, whichever project you're on). From the counter
  # that's JSON, and the page carries on; without it, the page comes back and Clippy says what it takes.
  def update
    if current_user.update(shop_params)
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "prize_changed",
        properties: { prize: @project.prize, prize_color: @project.console_color.id, prize_options: @project.prize_choices,
                      price: @project.prize_price }
      ) if Rails.configuration.x.posthog_configured

      respond_to do |format|
        format.html { flash[:shop] = "picked"; redirect_to shop_path }
        format.json { render json: helpers.shop_state_data(@project) }
      end
    else
      error = current_user.errors.full_messages.first
      # The shop as it was, with why it didn't change.
      current_user.restore_attributes(%w[prize prize_color prize_options])
      respond_to do |format|
        format.html { flash.now[:shop_error] = error; render :show, status: :unprocessable_entity }
        format.json { render json: { error: }, status: :unprocessable_entity }
      end
    end
  end

  private
    # An admin can see the shop as if it shipped to another region, to check what people there see: ?as_region=in,
    # kept for the session (blank goes back to their address). Only the shop page and picking use it; buying is
    # always for where they live.
    def admin_region
      return unless current_user&.admin?

      if params.key?(:as_region)
        session[:admin_shop_region] = (params[:as_region] if Region.valid?(params[:as_region]))
        return redirect_to shop_path
      end
      Current.admin_shop_region = session[:admin_shop_region] if Region.valid?(session[:admin_shop_region])
    end

    def require_project
      @project = current_user&.project
      redirect_to onboarding_path unless @project
    end

    def shop_params
      params.expect(project: [ :prize, :prize_color, prize_options: {} ])
    end
end
