require "test_helper"

class SellerRequestTest < ActiveSupport::TestCase
  test "a link to a listing, for a console in the shop, that isn't where it comes from already" do
    project = projects(:orpheus)
    ask = project.user.seller_requests.build(prize: "miyoo", url: "  https://www.aliexpress.com/item/miyoo-mini-plus.html ")
    assert ask.save
    assert_equal "https://www.aliexpress.com/item/miyoo-mini-plus.html", ask.url
    assert_equal "aliexpress.com", ask.host
    assert ask.pending?
    assert_equal Console.find("miyoo"), ask.console

    not_a_link = project.user.seller_requests.build(prize: "rg35xx", url: "my cousin's shop")
    assert_not not_a_link.valid?
    assert_equal "that isn't a link to a listing", not_a_link.problem

    own_store = project.user.seller_requests.build(prize: "rg35xx", url: "https://anbernic.com/products/rg35xxpro")
    assert_not own_store.valid?
    assert_equal "that is Anbernic's store, where it comes from already", own_store.problem

    assert_not project.user.seller_requests.build(prize: "switch", url: "https://example.com/switch").valid?
  end

  test "one live ask a console: another after a no, not while one's waiting or approved" do
    project = projects(:orpheus)
    first = project.user.seller_requests.create!(prize: "miyoo", url: "https://example.com/a")
    again = project.user.seller_requests.build(prize: "miyoo", url: "https://example.com/b")
    assert_not again.valid?
    assert_equal "There's a link in for the Mini Plus already", again.problem
    assert project.user.seller_requests.build(prize: "rg35xx", url: "https://example.com/c").valid?, "a different console's fine"

    first.decide!("denied", by: users(:ana))
    assert again.valid?
    again.save!
    again.decide!("approved", by: users(:ana))
    assert_not project.user.seller_requests.build(prize: "miyoo", url: "https://example.com/d").valid?
  end

  test "an admin decides once" do
    ask = users(:ana).seller_requests.create!(prize: "rg28xx", url: "https://example.com/rg28xx")
    assert_not ask.decide!("maybe", by: users(:orpheus))
    assert ask.pending?

    travel_to Time.utc(2026, 10, 18, 15) do
      assert ask.decide!("approved", by: users(:orpheus))
    end
    assert ask.approved?
    assert_equal users(:orpheus), ask.decided_by
    assert_equal Time.utc(2026, 10, 18, 15), ask.decided_at

    assert_not ask.decide!("denied", by: users(:orpheus))
    assert ask.reload.approved?
  end

  test "approving with hours offers them; a yes prices it that way in the shop, for them only" do
    user = users(:orpheus)
    console = Console.find("rg28xx")
    shop = console.hours_for({}, user.region)
    ask = user.seller_requests.create!(prize: "rg28xx", url: "https://example.com/rg28xx")
    assert_equal shop, user.hours_for(console)

    assert ask.decide!("approved", by: users(:ana), hours: "3.5")
    assert ask.reload.offered?
    assert_equal 3.5, ask.hours
    assert_equal shop, ask.shop_hours
    assert_equal shop, User.find(user.id).hours_for(console), "nothing changes until they say yes"
    assert_not user.seller_requests.build(prize: "rg28xx", url: "https://example.com/other").valid?, "an offer is still live"

    assert ask.respond!(true)
    assert ask.reload.approved?
    fresh = User.find(user.id)
    assert_equal 3.5, fresh.hours_for(console)
    assert fresh.hours_table(console).values.all? { |hours| hours >= 3.5 }
    ana = User.find(users(:ana).id)
    assert_equal console.hours_for({}, ana.region), ana.hours_for(console), "only for who it was approved for"
    assert_not ask.respond!(false), "answered once"
  end

  test "a no to the hours keeps the maker's store at the shop's hours, and they can send another link" do
    user = users(:orpheus)
    console = Console.find("rg28xx")
    ask = user.seller_requests.create!(prize: "rg28xx", url: "https://example.com/rg28xx")
    ask.decide!("approved", by: users(:ana), hours: "30")

    assert ask.respond!(false)
    assert ask.reload.declined?
    assert_equal console.hours_for({}, user.region), User.find(user.id).hours_for(console)
    assert user.seller_requests.build(prize: "rg28xx", url: "https://example.com/other").valid?
  end

  test "blank hours keep the shop's, a no never sets any, and nonsense isn't saved" do
    user = users(:orpheus)
    kept = user.seller_requests.create!(prize: "rg28xx", url: "https://example.com/rg28xx")
    kept.decide!("approved", by: users(:ana), hours: "")
    assert kept.reload.approved?, "no hours, no offer: approved there and then"
    assert_nil kept.hours

    denied = user.seller_requests.create!(prize: "miyoo", url: "https://example.com/miyoo")
    denied.decide!("denied", by: users(:ana), hours: "4")
    assert_nil denied.reload.hours

    again = user.seller_requests.create!(prize: "miyoo", url: "https://example.com/miyoo2")
    assert_raises(ActiveRecord::RecordInvalid) { again.decide!("approved", by: users(:ana), hours: "-2") }
    assert again.reload.pending?
  end
end
