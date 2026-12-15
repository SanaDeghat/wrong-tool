# The shop's money: a console costs what it takes to get it to you, in US dollars (Console#price_for: its store's
# price and shipping where you live, plus any extras you add), and the hours it takes are that, a RATE dollars an
# hour. The prices stay here: the shop only ever shows hours.
module Shop
  RATE = 5

  # Hours for these dollars: always a whole number, always rounded up, so nothing's ever 7.4 hours and a part hour is
  # a whole one of building. (Rounded to a thousandth first, so 12.000000001 is 12, not 13.)
  def self.hours_for(dollars)
    (dollars.to_f / RATE).round(3).ceil
  end
end
