require "test_helper"

class SellerRequestsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @admins = Rails.configuration.x.admin_slack_ids
    Rails.configuration.x.admin_slack_ids = [ "U0KARTIKEY" ]
  end

  teardown { Rails.configuration.x.admin_slack_ids = @admins }

  test "sending a link from the counter: saved, the admins told, and the ask back as the shop shows it" do
    sign_in_as(users(:orpheus))
    post shop_seller_requests_path, params: { seller_request: { prize: "miyoo", url: "https://www.amazon.de/dp/B0MIYOO" } }, as: :json

    assert_response :success
    assert_equal({ "url" => "https://www.amazon.de/dp/B0MIYOO", "host" => "amazon.de", "status" => "pending", "label" => "in review" }, response.parsed_body)
    ask = users(:orpheus).seller_requests.sole
    assert_equal [ "miyoo", "pending" ], [ ask.prize, ask.status ]
    assert_equal [ "U0KARTIKEY" ], enqueued_jobs.select { |job| job[:job] == SlackMessageJob }.map { |job| job[:args].first }

    # The shop says so on the tile.
    get shop_path
    assert_select "a.shop__customize-value[href='https://www.amazon.de/dp/B0MIYOO']", "amazon.de · in review"
    assert_equal "in review", JSON.parse(css_select("[data-controller=shop]").first["data-shop-asks-value"]).dig("miyoo", "label")

    post shop_seller_requests_path, params: { seller_request: { prize: "miyoo", url: "https://example.com/again" } }, as: :json
    assert_response :unprocessable_entity
    assert_equal "There's a link in for the Mini Plus already", response.parsed_body["error"]

    post shop_seller_requests_path, params: { seller_request: { prize: "miyoo", url: "https://lomiyoo.com/products/miyoo-mini-plus" } }, as: :json
    assert_response :unprocessable_entity
  end

  test "offered hours: the shop shows the offer, and they take it or keep the store" do
    ask = users(:orpheus).seller_requests.create!(prize: "miyoo", url: "https://www.amazon.de/dp/B0MIYOO")
    ask.decide!("approved", by: users(:ana), hours: "7.5")
    sign_in_as(users(:orpheus))

    get shop_path
    assert_select ".shop__offer", text: /amazon\.de.*7\.5 hrs/m
    assert_select ".shop__offer form[action=?]", shop_seller_request_path(ask), 2

    patch shop_seller_request_path(ask), params: { answer: "accept" }
    assert_redirected_to shop_path
    assert ask.reload.approved?
    assert_match(/7\.5 hours from amazon\.de now/, flash[:shop_say])
    follow_redirect!
    assert_select ".shop__offer", 0

    patch shop_seller_request_path(ask), params: { answer: "decline" }
    assert ask.reload.approved?, "answered once"

    other = users(:orpheus).seller_requests.create!(prize: "rg35xx", url: "https://shop.example/rg35xx")
    other.decide!("approved", by: users(:ana), hours: "40")
    patch shop_seller_request_path(other), params: { answer: "decline" }
    assert other.reload.declined?
    assert_nil User.find(users(:orpheus).id).seller_hours["rg35xx"]

    anas = users(:ana).seller_requests.create!(prize: "miyoo", url: "https://shop.example/anas")
    anas.decide!("approved", by: users(:orpheus), hours: "5")
    patch shop_seller_request_path(anas), params: { answer: "accept" }
    assert_response :not_found
    assert anas.reload.offered?, "only theirs to answer"
  end

  test "after a no, the shop's back to the store, and another link can go in" do
    ask = users(:orpheus).seller_requests.create!(prize: "miyoo", url: "https://shop.example/miyoo")
    ask.decide!("denied", by: users(:ana))
    sign_in_as(users(:orpheus))

    get shop_path
    assert_select "a.shop__customize-value[href='https://lomiyoo.com/products/miyoo-mini-plus']", "Miyoo's store"
    post shop_seller_requests_path, params: { seller_request: { prize: "miyoo", url: "https://shop.example/miyoo-2" } }, as: :json
    assert_response :success
  end

  test "not without a project" do
    post shop_seller_requests_path, params: { seller_request: { prize: "miyoo", url: "https://example.com/a" } }, as: :json
    assert_response :not_found
  end

  private
    def sign_in_as(user)
      mock_hack_club_auth(uid: user.hca_id, slack_id: user.slack_id, email: user.email, name: user.name, first_name: user.first_name)
      post "/auth/hackclub"
      follow_redirect!
    end
end
