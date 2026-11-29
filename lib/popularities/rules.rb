module Popularities
  module Rules
    CALCULATION_VERSION = 1
    HALF_LIFE_DAYS = 14
    EXPIRY_DAYS = 180
    DECIMAL_PLACES = 6
    SECONDS_PER_DAY = 86_400

    WEIGHTS = {
      viewing: 3,
      rating: 2,
      watchlist: 1,
      collection: 1,
      stack: 1
    }.freeze

    # Exact Job#name values, not departments or partial name matches.
    CREW_JOBS = ["Director", "Creator", "Producer", "Executive Producer"].freeze
  end
end
