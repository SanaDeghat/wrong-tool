# The holiday layer: string lights, Santa hats, snow caps, snowfall and bows, laid over the app's own look from
# December 1 to New Year's Day. Snow can be turned off from the toolbar, and stays off (a cookie).
module Holiday
  SEASON = Date.new(2026, 12, 1)..Date.new(2027, 1, 1)

  def self.on?(date = Date.current) = SEASON.cover?(date)
end
