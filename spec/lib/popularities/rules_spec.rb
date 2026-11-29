require "rails_helper"

RSpec.describe Popularities::Rules do
  describe "calculation constants" do
    it "defines version one's decay window and stored precision" do
      expect(described_class::CALCULATION_VERSION).to eq(1)
      expect(described_class::HALF_LIFE_DAYS).to eq(14)
      expect(described_class::EXPIRY_DAYS).to eq(180)
      expect(described_class::DECIMAL_PLACES).to eq(6)
      expect(described_class::SECONDS_PER_DAY).to eq(86_400)
    end
  end

  describe "WEIGHTS" do
    it "defines the agreed contribution weights" do
      expect(described_class::WEIGHTS).to eq(viewing: 3, rating: 2, watchlist: 1, collection: 1, stack: 1)
    end
  end

  describe "CREW_JOBS" do
    it "lists only the exact eligible crew jobs" do
      expect(described_class::CREW_JOBS).to contain_exactly("Director", "Creator", "Producer", "Executive Producer")
    end
  end
end
