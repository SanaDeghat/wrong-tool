# Spending approved hours (User::Shopper#hours_to_spend, every project's) on a console, like money: one of each, as many as they cover,
# exactly as set up in the shop (colour, extras: priced into hours by Console#hours_for, for where they live: User::Shopper#region), from where (the maker's
# store, or a seller an admin approved for it: SellerRequest), to their address as it is then. It waits until an
# admin or shop staff orders it (Admin::OrdersController), with a link to follow it by (tracking, or the order on the
# seller's site), and Clippy DMs them then (OrderNotifier). While they've asked for another seller for it and nobody's
# decided, it can't be ordered: that decides where from (SellerRequest#decide! moves it).
class Order < ApplicationRecord
  STATUSES = %w[waiting ordered].freeze

  belongs_to :user
  # The project they were on when they bought it: only for showing.
  belongs_to :project, optional: true
  belongs_to :ordered_by, class_name: "User", optional: true
  # Whoever last wrote the staff note (note!).
  belongs_to :notes_by, class_name: "User", optional: true

  NOTES_MAX = 2000

  # Where to post it, as their address was when they bought it (User#address).
  serialize :address, coder: JSON
  encrypts :address

  normalizes :prize_options, with: ->(options) { Console.picks(options) }

  before_validation :price_and_route, on: :create

  validates :status, inclusion: { in: STATUSES }
  validates :notes, length: { maximum: NOTES_MAX }
  validates :prize, inclusion: { in: Console.ids }
  validates :prize, uniqueness: { scope: :user_id, message: "is one you've bought already" }
  validate :as_its_maker_sells_it, :ships_where_they_live, :covered_by_approved_hours, :addressed, on: :create

  scope :waiting, -> { where(status: "waiting") }
  scope :ordered, -> { where(status: "ordered") }

  def waiting? = status == "waiting"
  def ordered? = status == "ordered"

  def console = Console.find(prize)
  def color = console.color(prize_color)

  # "Miyoo Mini Plus in gray, 64GB", as it was bought.
  def configuration
    return console.card_label(prize_options) if console.gift_card? # "$15 Epic Games gift card": the store and amount to buy

    [ "#{console.full} in #{color.label}", console.extras_label(prize_options) ].compact.join(", ")
  end

  # Where it's ordered from: "Miyoo's store", or the approved seller's site.
  def seller_name
    seller_url == console.url_for(prize_options) ? console.seller_for(prize_options).name : URI(seller_url).host.to_s.delete_prefix("www.")
  end

  # Why it can't be bought, as Clippy says it.
  def problem
    error = errors.first
    error&.attribute == :prize ? "#{console&.name || "That"} #{error.message}" : error&.message
  end

  # The ask for another seller for it that isn't settled yet (waiting on an admin, or on them to say yes to the hours
  # they were offered), if there is one.
  def pending_seller_request
    user.seller_requests.unsettled.find_by(prize:)
  end

  # Ordered, once, with the link to follow it by if there is one (tracking, or the order on the seller's site; blank
  # when there's neither, like a gift card sent straight to their email). Why not, if it can't be: Clippy's line for
  # the queue.
  def ordered!(by:, tracking_url:)
    tracking_url = tracking_url.to_s.strip
    return "That one's been ordered already." unless waiting?
    if (ask = pending_seller_request)
      return "They've been offered #{ask.host} at #{ask.hours.to_f.round(1).to_s.delete_suffix(".0")} hours and haven't answered yet." if ask.offered?
      return "They've asked for it from #{ask.host}. Approve or deny that first, so it's ordered from the right place."
    end
    if tracking_url.present? && !tracking_url.match?(SellerRequest::URL_FORMAT)
      return "That isn't a link. Paste the tracking or order link, or leave it empty if there isn't one."
    end

    update!(status: "ordered", ordered_by: by, ordered_at: Time.current, tracking_url: tracking_url.presence)
    OrderNotifier.ordered(self)
    nil
  end

  # The staff's note on it, for the queue, as written (blank clears it), with who wrote it and when. Only staff see
  # it: never the person who bought it.
  def note!(text, by:)
    update!(notes: text.to_s.strip.presence, notes_by: by, notes_at: Time.current)
  end

  # "ups.com", for the queue.
  def tracking_host = tracking_url && URI(tracking_url).host.to_s.delete_prefix("www.")

  private
    # Its hours, its every option (defaults for any not made), its colour (the first if none), where it comes from
    # and where it goes, all as they are now.
    def price_and_route
      return unless console && user

      @unknown_options = console.unknown_choices(prize_options)
      self.prize_options = console.choices_for(prize_options)
      self.prize_color = prize_color.presence || console.default_color.id
      self.hours = user.hours_for(console, prize_options)
      self.seller_url ||= user.seller_requests.find_by(prize:, status: "approved")&.url || console.url_for(prize_options)
      self.address ||= user.address
    end

    def as_its_maker_sells_it
      return unless console

      errors.add(:base, "That colour isn't one the #{console.name} comes in.") unless color
      errors.add(:base, "The #{console.name} doesn't come with that.") if @unknown_options.present?
    end

    def ships_where_they_live
      return unless console && user && errors.empty? && !user.can_get?(console)

      errors.add(:base, console.sold_out? ? "#{console.unavailable_because}, so it can't be bought." :
                                            "#{console.unavailable_because(user.region)}, so it can't be bought there.")
    end

    def covered_by_approved_hours
      return unless user && hours && errors.empty?

      left = user.hours_to_spend
      errors.add(:base, "That's #{hours.to_f.round(1).to_s.delete_suffix(".0")} hours, and you've #{left.round(1).to_s.delete_suffix(".0")} approved to spend.") if hours > left
    end

    def addressed
      errors.add(:base, "We need your address to post it. Share it through Hack Club first.") if user&.needs_address?
    end
end
