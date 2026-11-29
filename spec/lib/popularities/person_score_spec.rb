require "rails_helper"

RSpec.describe Popularities::PersonScore do
  def credit(type, id, kind: :cast, job: nil, show_id: nil)
    source = Popularities::Source.new(item_type: type, item_id: id, show_id:)
    Popularities::Credit.new(source:, kind:, job_name: job)
  end

  def calculate(credits, scores = {})
    described_class.new(credits:, title_scores: scores).calculate
  end

  describe "#initialize" do
    it "uses the supplied credits and title scores" do
      credits = [credit("Movie", 1), credit("Movie", 2), credit("Show", 1)]
      scores = {["Movie", 1] => 54, ["Movie", 2] => 20, ["Show", 1] => 80}
      calculator = described_class.new(credits:, title_scores: scores)
      expect(calculator.calculate).to eq(154)
    end
  end

  describe "#calculate" do
    it "scores a person with no eligible titles as zero" do
      expect(calculate([])).to eq(0)
      expect(calculate([credit("Movie", 1)])).to eq(0)
    end

    it "counts a movie once when a person acts, directs, and produces it" do
      credits = [
        credit("Movie", 1),
        credit("Movie", 1, kind: :crew, job: "Director"),
        credit("Movie", 1, kind: :crew, job: "Producer")
      ]
      expect(calculate(credits, {["Movie", 1] => 54})).to eq(54)
    end

    it "includes regulars and deduplicates seasons and episode directing credits" do
      credits = [
        credit("Show", 1), credit("Season", 10, show_id: 1),
        credit("Episode", 100, show_id: 1, kind: :crew, job: "Director"),
        credit("Episode", 101, show_id: 1, kind: :crew, job: "Director")
      ]
      expect(calculate(credits, {["Show", 1] => 80})).to eq(80)
    end

    it "excludes episode guest stars but includes the same person's regular credit" do
      guest = credit("Episode", 1, show_id: 1)
      scores = {["Show", 1] => 80}
      expect(calculate([guest], scores)).to eq(0)
      expect(calculate([guest, credit("Season", 10, show_id: 1)], scores)).to eq(80)
    end

    ["Director", "Creator", "Producer", "Executive Producer"].each do |job|
      it "includes the exact #{job} crew role" do
        expect(calculate([credit("Movie", 1, kind: :crew, job:)], {["Movie", 1] => 10})).to eq(10)
      end
    end

    ["Director of Photography", "Co-Producer", "Writer", "producer", nil].each do |job|
      it "excludes non-allowlisted crew role #{job.inspect}" do
        expect(calculate([credit("Movie", 1, kind: :crew, job:)], {["Movie", 1] => 10})).to eq(0)
      end
    end

    it "drops to zero when credits or title scores are removed" do
      credits = [credit("Movie", 1)]
      expect(calculate(credits, {["Movie", 1] => 0})).to eq(0)
      expect(calculate([], {["Movie", 1] => 54})).to eq(0)
    end

    it "adds decimal scores without losing precision to floating-point summation" do
      credits = [credit("Movie", 1), credit("Movie", 2)]
      expect(calculate(credits, {["Movie", 1] => "0.1", ["Movie", 2] => "0.2"})).to eq(BigDecimal("0.3"))
    end

    [-1, Float::INFINITY, Float::NAN].each do |invalid_score|
      it "rejects invalid title score #{invalid_score}" do
        expect { calculate([credit("Movie", 1)], {["Movie", 1] => invalid_score}) }
          .to raise_error(ArgumentError, /finite and non-negative/)
      end
    end
  end
end
