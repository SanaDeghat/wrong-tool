# What's true for this request only.
class Current < ActiveSupport::CurrentAttributes
  # An admin looking at the shop as if it shipped somewhere else (ShopController#admin_region): every hour in the shop,
  # and what's in it, comes out for that region instead of their address's (User::Shopper#region).
  attribute :admin_shop_region
end
