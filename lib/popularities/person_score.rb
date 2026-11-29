module Popularities
  # Inputs are credits for one person and already-calculated title scores.
  # Title score keys are ["Movie", id] or ["Show", id]. Missing titles score zero.
  class PersonScore
    def initialize(credits:, title_scores:)
      @credits = credits
      @title_scores = title_scores
    end

    def calculate
      titles = @credits.select(&:eligible?).map { |credit| credit.source.title_key }.uniq

      total = titles.sum(BigDecimal(0)) do |title|
        score = BigDecimal(@title_scores.fetch(title, 0).to_s)
        raise ArgumentError, "Title scores must be finite and non-negative" unless score.finite? && score >= 0

        score
      end

      # Title scores already include decay. Do not decay a person's sum again.
      total.round(Rules::DECIMAL_PLACES)
    end
  end
end
