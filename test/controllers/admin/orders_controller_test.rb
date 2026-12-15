require "test_helper"

class Admin::OrdersControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @admins = Rails.configuration.x.admin_slack_ids
    Rails.configuration.x.admin_slack_ids = [ "U0ORPHEUS" ]
    @order = users(:ana).orders.new(prize: "miyoo", prize_color: "purple", prize_options: { storage: "64" }, hours: 10,
                                       seller_url: "https://www.amazon.de/dp/B0MIYOO", address: HQ_ADDRESS)
    @order.save!(validate: false) # as if their approved hours covered it
  end

  teardown { Rails.configuration.x.admin_slack_ids = @admins }

  test "admins see what's to order, from where, and mark it ordered" do
    sign_in_as(users(:orpheus))
    get admin_orders_path

    assert_response :success
    assert_select ".formula-bar__content", /1 to order/
    assert_select ".admin__nav a[aria-current=page]", "Orders"
    assert_select "tr##{dom_id(@order)}", text: /Ana Lovelace.*ana@hackclub\.com.*Miyoo Mini Plus in purple, 64GB.*amazon\.de.*a seller we approved.*10 hrs/m
    assert_select "tr##{dom_id(@order)} a[href='https://www.amazon.de/dp/B0MIYOO']", "amazon.de"
    assert_select "tr##{dom_id(@order)} .admin__address", /15 Falls Rd\s+Shelburne, VT 05482\s+US/
    assert_select "tr##{dom_id(@order)} .admin__phone", /No phone: look it up on Hack Club Auth/

    @order.user.update!(phone_number: "+1 (802) 555-0142")
    get admin_orders_path
    assert_select "tr##{dom_id(@order)} .admin__phone a[href='tel:+18025550142']", "+1 (802) 555-0142"

    patch admin_order_path(@order), params: { tracking_url: "1Z999" }
    assert @order.reload.waiting?, "not with something that isn't a link"
    assert_equal "That isn't a link. Paste the tracking or order link, or leave it empty if there isn't one.", flash[:alert]

    patch admin_order_path(@order), params: { tracking_url: "https://www.ups.com/track?tracknum=1Z999" }
    assert_redirected_to admin_orders_path
    assert @order.reload.ordered?
    assert_equal "https://www.ups.com/track?tracknum=1Z999", @order.tracking_url
    assert_equal users(:orpheus), @order.ordered_by
    dm = enqueued_jobs.find { |job| job[:job] == SlackMessageJob && job[:args].first == "U0ANA" }
    assert_match(/Your Miyoo Mini Plus in purple, 64GB is ordered\. It'll get to you from amazon\.de\./, dm[:args].second)

    follow_redirect!
    assert_select ".formula-bar__content", /0 to order/
    assert_select "tr##{dom_id(@order)} form[action=?]", admin_order_path(@order), 0, "nothing left to mark"
    assert_select "tr##{dom_id(@order)} form[action=?]", note_admin_order_path(@order), 1, "but notes stay open"
    assert_select "tr##{dom_id(@order)} [data-decision=approved]", /Orpheus/
    assert_select "tr##{dom_id(@order)} a[href=?]", "https://www.ups.com/track?tracknum=1Z999", "ups.com"

    patch admin_order_path(@order), params: { tracking_url: "https://www.ups.com/track?tracknum=1Z000" }
    assert_equal "That one's been ordered already.", flash[:alert]
    assert_equal "https://www.ups.com/track?tracknum=1Z999", @order.reload.tracking_url
  end

  test "an order whose owner's asked for another seller waits on that, decided from the queue" do
    @order.update_columns(seller_url: Console.find("miyoo").url)
    ask = users(:ana).seller_requests.create!(prize: "miyoo", url: "https://www.amazon.de/dp/B0MIYOO2")
    sign_in_as(users(:orpheus))
    get admin_orders_path

    assert_select ".formula-bar__content", /1 to order, 1 waiting on a seller/
    assert_select "tr##{dom_id(@order)} [data-pending-seller]", /Asked for it from amazon\.de/
    assert_select "tr##{dom_id(@order)} input[name=tracking_url]", 0
    assert_select "tr##{dom_id(@order)} form[action=?]", admin_seller_request_path(ask), 2

    patch admin_order_path(@order), params: { tracking_url: "https://lomiyoo.com/account/orders/1" }
    assert @order.reload.waiting?
    assert_match(/asked for it from amazon\.de/, flash[:alert])

    patch admin_seller_request_path(ask), params: { decision: "approved", from: "orders" }
    assert_redirected_to admin_orders_path
    assert ask.reload.approved?
    assert_equal "https://www.amazon.de/dp/B0MIYOO2", @order.reload.seller_url, "it's ordered from the seller approved"

    follow_redirect!
    assert_select "tr##{dom_id(@order)} [data-pending-seller]", 0
    assert_select "tr##{dom_id(@order)} input[name=tracking_url]"
  end

  test "shop staff can order, and decide sellers, but see no other admin page" do
    users(:ana).update!(review_roles: [ "shop" ])
    sign_in_as(users(:ana))

    get admin_root_path
    assert_response :success
    assert_select ".admin__nav a", text: "Orders"
    assert_select ".admin__nav a", text: "Sellers"
    assert_select ".admin__nav a", text: "People", count: 0
    assert_select ".admin__nav a", text: "Review", count: 0

    get admin_orders_path
    assert_response :success
    get admin_seller_requests_path
    assert_response :success
    get admin_users_path
    assert_response :not_found
    get admin_projects_path
    assert_response :not_found

    patch admin_order_path(@order), params: { tracking_url: "https://track.aftership.com/x1" }
    assert @order.reload.ordered?
    assert_equal users(:ana), @order.ordered_by
  end

  test "nobody else can see it, or order" do
    get admin_orders_path
    assert_response :not_found

    sign_in_as(users(:ana))
    users(:ana).update!(review_roles: %w[reviewer fraud])
    patch admin_order_path(@order), params: { tracking_url: "https://www.ups.com/track?tracknum=1Z999" }
    assert_response :not_found
    assert @order.reload.waiting?
  end

  test "staff leave a note on an order for the team, and see who last edited it" do
    sign_in_as(users(:orpheus))
    get admin_orders_path
    assert_select "tr##{dom_id(@order)} form[action=?] textarea[name=notes]", note_admin_order_path(@order)

    patch note_admin_order_path(@order), params: { notes: "  Asked for a gift receipt. Check the colour with them first.  " }
    assert_redirected_to admin_orders_path(anchor: dom_id(@order))
    assert_equal [ "Asked for a gift receipt. Check the colour with them first.", users(:orpheus) ], @order.reload.values_at(:notes, :notes_by)
    follow_redirect!
    assert_select "tr##{dom_id(@order)} textarea[name=notes]", "Asked for a gift receipt. Check the colour with them first."
    assert_select "tr##{dom_id(@order)} .admin__notes small", /Last edited by Orpheus/

    patch note_admin_order_path(@order), params: { notes: "x" * (Order::NOTES_MAX + 1) }
    assert_match(/too long/, flash[:alert])
    patch note_admin_order_path(@order), params: { notes: "" }
    assert_nil @order.reload.notes, "blank clears it"
  end

  test "only staff can leave notes" do
    sign_in_as(users(:ana))
    patch note_admin_order_path(@order), params: { notes: "hi" }
    assert_response :not_found
    assert_nil @order.reload.notes
  end

  private
    def sign_in_as(user)
      mock_hack_club_auth(uid: user.hca_id, slack_id: user.slack_id, email: user.email, name: user.name, first_name: user.first_name)
      post "/auth/hackclub"
      follow_redirect!
    end
end
