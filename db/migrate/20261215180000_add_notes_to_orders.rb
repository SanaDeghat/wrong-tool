# Staff notes on an order, for the fulfillment queue (Admin::OrdersController#note): who last wrote it, and when.
# Never shown to the person who bought it.
class AddNotesToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :notes, :text
    add_reference :orders, :notes_by, foreign_key: { to_table: :users }
    add_column :orders, :notes_at, :datetime
  end
end
