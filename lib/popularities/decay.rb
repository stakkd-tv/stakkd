module Popularities
  class Decay
    def initialize(at:)
      raise ArgumentError, "Calculation time must be a Time" unless at.is_a?(Time)

      @at = at
    end

    def valid_time?(activity_at)
      return false if activity_at.nil?
      unless activity_at.is_a?(Time)
        raise ArgumentError, "Activity time must be a Time or nil; convert dates before calculating"
      end

      activity_at <= @at
    end

    def contribution(weight:, activity_at:)
      return BigDecimal(0) unless valid_time?(activity_at)

      days_old = (@at - activity_at) / Rules::SECONDS_PER_DAY
      return BigDecimal(0) if days_old >= Rules::EXPIRY_DAYS

      # Every fourteen days, half of the previous contribution remains.
      half_lives_elapsed = days_old / Rules::HALF_LIFE_DAYS
      remaining_fraction = 0.5**half_lives_elapsed

      # Exponentiation uses floating point. Sum its results as decimals and
      # round only the finished scores, not each person's contribution.
      BigDecimal((weight * remaining_fraction).to_s)
    end
  end
end
