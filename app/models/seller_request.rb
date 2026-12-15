# Asking for a console from another seller than the one the shop orders from (Console#vendor): a link to the same
# console somewhere nearer, so it gets to you without customs. One live ask (waiting or approved) per console for
# someone; an admin approves or denies it (Admin::SellerRequestsController), and Clippy DMs them either way
# (SellerRequestNotifier). Approving can set what the console takes them from there, in hours (`hours`: alt sellers
# have their own rate): then it's offered, and they say yes or no in the shop (respond!). A yes approves it, and the
# shop shows them those hours instead of its own (User::Shopper#hours_for); a no (declined) leaves it with the maker's
# store at the shop's hours. Approved, that's where the console's ordered from if it's their pick, and where it's
# bought and waiting to be ordered, the order moves to it. Once a console's ordered, it's too late to ask.
class SellerRequest < ApplicationRecord
  STATUSES = %w[pending offered approved denied declined].freeze
  DECISIONS = %w[approved denied].freeze
  # Still in play: waiting on an admin, waiting on them (offered), or approved.
  LIVE = %w[pending offered approved].freeze
  # Not settled yet, so a bought one can't be ordered: waiting on an admin, or on them.
  UNSETTLED = %w[pending offered].freeze
  URL_MAX = 2000
  URL_FORMAT = %r{\Ahttps?://[^\s/]+\.[^\s/]+(/\S*)?\z}

  belongs_to :user
  # The project they were on when they asked: only for showing.
  belongs_to :project, optional: true
  belongs_to :decided_by, class_name: "User", optional: true

  normalizes :url, with: ->(url) { url.strip }

  validates :status, inclusion: { in: STATUSES }
  validates :prize, inclusion: { in: Console.ids }
  validates :url, format: { with: URL_FORMAT, message: "isn't a link to a listing" },
                  length: { maximum: URL_MAX }
  validates :hours, numericality: { greater_than: 0, less_than: 1000 }, allow_nil: true
  validate :not_the_shops_seller, :one_live_ask_per_console, :not_ordered_yet, :in_the_shop_for_them, on: :create

  scope :pending, -> { where(status: "pending") }
  scope :decided, -> { where.not(status: "pending") }
  scope :live, -> { where(status: LIVE) }
  scope :unsettled, -> { where(status: UNSETTLED) }
  scope :offered, -> { where(status: "offered") }

  def pending? = status == "pending"
  def offered? = status == "offered"
  def approved? = status == "approved"
  def denied? = status == "denied"
  def declined? = status == "declined"

  def console = Console.find(prize)

  # Theirs for this console, if they've bought it.
  def order = user.orders.find_by(prize:)

  # "aliexpress.com", for a sentence.
  def host = URI(url).host.to_s.delete_prefix("www.")

  # An admin's call, made once: false if it's been made already (or isn't a decision). Approving can say what the
  # console takes from this seller (`hours`): then it's offered to them to say yes or no to (respond!), rather than
  # approved. Blank keeps the shop's hours, and it's approved there and then.
  def decide!(decision, by:, hours: nil)
    return false unless pending? && DECISIONS.include?(decision)

    hours = (hours.presence if decision == "approved")
    status = hours ? "offered" : decision
    transaction do
      update!(status:, decided_by: by, decided_at: Time.current, hours:)
      move_order if approved?
    end
    SellerRequestNotifier.decided(self)
    true
  end

  # Their answer to the hours they were offered: a yes approves it at those hours, a no leaves the console with its
  # maker's store at the shop's hours (and they can send another link). Once: false if there's no offer to answer.
  def respond!(accept)
    return false unless offered?

    transaction do
      update!(status: accept ? "approved" : "declined")
      move_order if approved?
    end
    true
  end

  # What it takes them from the shop's own seller, for comparing with `hours`.
  def shop_hours = console.hours_for({}, user.region)

  # Why it can't be sent, as Clippy says it: "that isn't a link to a listing".
  def problem
    error = errors.first
    error&.attribute == :url ? "that #{error.message}" : error&.full_message
  end

  private
    # Bought and waiting to be ordered: it's ordered from here now, and if that makes it fewer hours, the difference
    # goes back to spend (never more: it's paid for).
    def move_order
      return unless (waiting = order)&.waiting?

      repriced = User.find(user_id).hours_for(console, waiting.prize_options)
      waiting.update!(seller_url: url, hours: [ repriced, waiting.hours ].min)
    end

    def not_the_shops_seller
      return unless console && errors[:url].empty? && host == console.site.delete_prefix("www.")

      errors.add(:url, "is #{console.vendor.name}, where it comes from already")
    end

    def one_live_ask_per_console
      return unless user && SellerRequest.live.exists?(user:, prize:)

      errors.add(:base, "There's a link in for the #{console&.name} already")
    end

    def in_the_shop_for_them
      return unless user && console && !user.ships_here?(console)

      errors.add(:base, "The #{console.name} doesn't ship to #{Region.name(user.region)}, so it isn't in the shop for you")
    end

    def not_ordered_yet
      return unless user&.orders&.ordered&.exists?(prize:)

      errors.add(:base, "Your #{console&.name} is ordered already, so it's too late to change where from")
    end
end
