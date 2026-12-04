module Popularities
  # Shared by movies and shows: both sum one contribution per user/signal.
  # This in-memory calculator specifies the rules. Background jobs should
  # group source data in SQL rather than load the catalogue into Ruby.
  class TitleScore
    def initialize(title:, activities:, at:)
      unless %w[Movie Show].include?(title.item_type)
        raise ArgumentError, "Calculate a movie or show score, not a season or episode score"
      end

      @title = title
      @activities = activities
      @at = at
      @decay = Decay.new(at:)
    end

    def calculate
      totals = Rules::WEIGHTS.keys.to_h { |signal| [signal, BigDecimal(0)] }

      matching_activities.group_by { |activity| [activity.user_id, activity.signal] }.each_value do |evidence|
        signal = evidence.first.signal
        activity_at = contribution_time(evidence, signal)
        totals[signal] += @decay.contribution(weight: Rules::WEIGHTS.fetch(signal), activity_at:)
      end

      result = totals.to_h { |signal, score| [:"#{signal}_score", score.round(Rules::DECIMAL_PLACES)] }
      result.merge(
        score: totals.values.sum.round(Rules::DECIMAL_PLACES),
        calculated_at: @at,
        calculation_version: Rules::CALCULATION_VERSION
      )
    end

    private

    def matching_activities
      @activities.select { |activity| activity.source.title_key == @title.title_key }
    end

    def contribution_time(evidence, signal)
      timestamps = evidence.select(&:active).map(&:activity_at).select { |timestamp| @decay.valid_time?(timestamp) }

      # Multiple active entries for a show still produce a single contribution.
      (signal == :viewing) ? timestamps.max : timestamps.min
    end
  end
end
