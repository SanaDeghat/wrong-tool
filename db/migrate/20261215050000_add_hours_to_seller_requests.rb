# What a console takes, in hours, from another seller an admin approved (SellerRequest#hours): blank keeps the shop's.
class AddHoursToSellerRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :seller_requests, :hours, :decimal, precision: 6, scale: 2
  end
end
