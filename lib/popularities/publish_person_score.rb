module Popularities
  class PublishPersonScore < PublishScore
    private

    def calculate_score(at:)
      # Title scores already include decay. Sum each eligible title once.
      {
        score: CreditLookup.new.title_popularities_for(@item).sum(:score),
        calculated_at: at,
        calculation_version: Rules::CALCULATION_VERSION,
        next_refresh_at: nil
      }
    end
  end
end
