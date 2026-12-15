# Everyone who's asked for a console from another seller (SellerRequest): waiting first, oldest at the top, then
# decided. Approve or deny here (or from the orders queue, which comes back there); Clippy tells them either way
# (SellerRequestNotifier). For admins and shop staff.
class Admin::SellerRequestsController < Admin::BaseController
  for_shop_staff

  def index
    @pending = SellerRequest.pending.includes(:user, :project).order(:created_at)
    @decided = SellerRequest.decided.includes(:decided_by, :user, :project).order(decided_at: :desc)
  end

  def update
    ask = SellerRequest.find(params[:id])
    back = params[:from] == "orders" ? admin_orders_path : admin_seller_requests_path
    decided = ask.decide!(params[:decision].to_s, by: current_user, hours: params[:hours])
    redirect_to back, alert: ("That one's been decided already." unless decided)
  rescue ActiveRecord::RecordInvalid => invalid
    redirect_to back, alert: "Hours #{invalid.record.errors[:hours].first || "aren't right"}."
  end
end
