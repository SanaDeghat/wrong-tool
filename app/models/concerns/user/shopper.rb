# What you're working towards in the shop, and what you have to spend there. Every project of yours adds to one
# balance: its approved hours (Project#hours_approved) all count, and what you buy (Order) comes out of the lot. The
# console you picked (prize), its colour and its extras are yours too, whichever project you're on.
module User::Shopper
  extend ActiveSupport::Concern

  included do
    has_many :orders, dependent: :destroy
    has_many :seller_requests, dependent: :destroy

    normalizes :prize_options, with: ->(options) { Console.picks(options) }

    validates :prize, inclusion: { in: ->(_) { Console.ids } }, allow_nil: true
    # Changing console drops the colour and extras, unless the new console has them too (grey, a 128 GB card).
    before_validation :drop_picks_of_other_console, if: :will_save_change_to_prize?
    validate :prize_color_is_one_it_comes_in
    validate :prize_options_are_ones_it_offers
    validate :prize_ships_here, if: :will_save_change_to_prize?, unless: :pledging
  end

  # The console you're building towards.
  def console
    prize && Console.find(prize)
  end

  # The colour of it you picked, or the first it comes in.
  def console_color
    console && (console.color(prize_color) || console.default_color)
  end

  # "ANBERNIC RG35XX Pro in transparent teal" (just "Nintendo Switch 2" when it comes in one colour)
  def prize_name
    return console.full if console.colors.one?

    "#{console.full} in #{console_color.label}"
  end

  # The extras you picked, with the defaults for any you didn't: { "storage" => "128", "bag" => "no" }.
  def prize_choices
    console.choices_for(prize_options)
  end

  # "ANBERNIC RG35XX Pro in transparent teal, 128 GB card"
  def prize_configuration
    [ prize_name, console.extras_label(prize_options) ].compact.join(", ")
  end

  # Where your prizes ship to (Region), from your address's country: what everything in the shop costs you goes by
  # it. Without an address yet, the United States, until Hack Club shares one.
  def region
    Current.admin_shop_region || home_region
  end

  # Where your address is, whatever an admin's looking at the shop as (Current.admin_shop_region).
  def home_region
    fields = address.is_a?(Hash) ? address : User.address_from(address)
    Region.for_country(fields&.dig("country"))
  end

  # What your pick costs, delivered to where you are (Console#price_for).
  def prize_price
    console.price_for(prize_options, region)
  end

  # The hours your pick takes where you are (Console#hours_for: a promised prize is 10 as it comes; the rest is
  # priced).
  def hours_needed
    hours_for(console, prize_options)
  end

  # The hours a console takes you, with these choices: as the shop prices it where you live (Console#hours_for),
  # unless an admin approved another seller for it and said what it takes from there (SellerRequest#hours). Then
  # that, plus whatever your extras add over its defaults.
  def hours_for(console, picked = {})
    shop = console.hours_for(picked, region)
    return shop unless (seller = seller_hours[console.id])

    seller + [ shop - console.hours_for({}, region), 0 ].max
  end

  # Console#hours_table, for you: every way of picking it, in your hours (hours_for).
  def hours_table(console)
    table = console.hours_table(region)
    return table unless (seller = seller_hours[console.id])

    base = console.hours_for({}, region)
    table.transform_values { |hours| seller + [ hours - base, 0 ].max }
  end

  # { "miyoo" => 8.0 }: what admins said each console takes you from another seller they approved.
  def seller_hours
    @seller_hours ||= seller_requests.where(status: "approved").where.not(hours: nil).pluck(:prize, :hours)
                                     .to_h { |prize, hours| [ prize, hours.to_f ] }
  end

  # Hours on every project of yours, since Hackatime time started counting, as of the last sync.
  def hours_logged
    @hours_logged ||= hours_in(Program::HACKATIME_START..)
  end

  # How many more hours than you've built (less what you've spent) your pick takes.
  def hours_to_go
    [ (hours_needed - hours_unspent_logged).round(1), 0 ].max
  end

  # Your hours, less what you've spent, cover your pick.
  def afford?(hours = hours_logged)
    hours - hours_spent >= hours_needed
  end

  # The hours every project's ships got approved with, added up (each project's is its most: Project#hours_approved):
  # the shop spends them like money. Asked of the database each time, so a ship approved a moment ago counts.
  def hours_approved
    Ship.approved.where(project_id: projects.ids).group(:project_id).maximum(Arel.sql("COALESCE(approved_hours, hours)"))
        .values.sum.to_f
  end

  # Here for the first round: YSWS eligible, with a game from before this round started. They're who Clippy tells
  # wrong tool is back, and who the welcome back bonus is for.
  def returning?
    ysws_eligible? && projects.any? { |project| project.created_at < Program::DATES.begin.in_time_zone(time_zone) }
  end

  # The welcome back bonus (Program::WELCOME_BACK), in hours to spend: yours once a game you built enough of this
  # round, and shipped in time, is approved. Once, however many games get there.
  def welcome_back_hours
    return 0 unless returning? && projects.any?(&:welcome_back_earned?)

    Program::WELCOME_BACK[:bonus_hours]
  end

  # What you've spent in the shop (orders made, not one being made), and what's left of your approved hours to spend.
  def hours_spent
    orders.select(&:persisted?).sum(&:hours).to_f
  end

  def hours_to_spend
    [ (hours_approved + welcome_back_hours - hours_spent).round(2), 0 ].max
  end

  # The hours you've logged that haven't been spent: what's working towards the next thing.
  def hours_unspent_logged
    [ hours_logged - hours_spent, 0 ].max
  end

  # Your order for a console, if you've bought one.
  def order_for(prize_id)
    orders.find { |order| order.persisted? && order.prize == prize_id }
  end

  # What's left to spend covers your pick as it's set up, it's in the shop for you, and you've not bought one already.
  def claimable?
    console.present? && order_for(prize).nil? && can_get?(console) && hours_to_spend >= hours_needed && !needs_address?
  end

  # Set while onboarding saves the prize you aim for (ProjectsController#create): that's a goal, not a purchase, so one
  # that doesn't ship to you is let through, and the shop says so and asks you to pick another.
  attr_accessor :pledging

  # Its store ships it to where you live (Console#ships_to?): if not, it isn't in the shop for you.
  def ships_here?(console) = console.ships_to?(region)

  # In the shop for you, to pick or buy: in stock and its store ships to where you live (Console#available_in?), or
  # an admin approved another seller for it, which is where it'd come from instead (sold out or not shipped here).
  def can_get?(console) = console.available_in?(region) || approved_seller?(console)

  def approved_seller?(console)
    @approved_sellers ||= seller_requests.where(status: "approved").pluck(:prize).to_set
    @approved_sellers.include?(console.id)
  end

  private
    def drop_picks_of_other_console
      self.prize_color = nil unless console&.color(prize_color)
      self.prize_options = Console.picks(prize_options).select { |option, choice| console&.option(option)&.choice(choice) }
    end

    def prize_options_are_ones_it_offers
      return if console.nil? || prize_options.blank?
      unknown = console.unknown_choices(prize_options)
      errors.add(:prize_options, "include #{unknown.to_sentence}, which the #{console.name} doesn't offer") if unknown.any?
    end

    # Picking one that's sold out, or that its store won't ship to where you live: no. (One you'd picked before it sold
    # out, before you moved or before it stopped shipping there, stays yours to look at, but can't be bought.)
    def prize_ships_here
      return if console.nil? || can_get?(console)

      errors.add(:base, "#{console.unavailable_because(region)}, so it isn't in the shop for you")
    end

    def prize_color_is_one_it_comes_in
      return if prize_color.blank? || console.nil?
      errors.add(:prize_color, "isn't one the #{console.name} comes in") unless console.color(prize_color)
    end
end
