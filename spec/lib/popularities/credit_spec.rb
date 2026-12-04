require "rails_helper"

RSpec.describe Popularities::Credit do
  def source(type) = Popularities::Source.new(item_type: type, item_id: 1, show_id: 2)

  describe "#initialize" do
    it "preserves a cast credit with no crew job" do
      record = source("Movie")
      expect(described_class.new(source: record, kind: :cast).to_h).to eq(source: record, kind: :cast, job_name: nil)
    end

    it "preserves the exact crew job name" do
      credit = described_class.new(source: source("Movie"), kind: :crew, job_name: "Executive Producer")
      expect(credit.job_name).to eq("Executive Producer")
    end

    it "rejects unknown credit kinds" do
      expect { described_class.new(source: source("Movie"), kind: :guest) }
        .to raise_error(ArgumentError, /Credit kind must be cast or crew/)
    end
  end

  describe ".eligible?" do
    context "for cast credits" do
      %w[Movie Show Season].each do |type|
        it "includes #{type} regular cast" do
          expect(described_class.eligible?(record_type: type, kind: :cast)).to be(true)
        end
      end

      it "excludes episode guest stars" do
        expect(described_class.eligible?(record_type: "Episode", kind: :cast)).to be(false)
      end
    end

    context "for crew credits" do
      ["Director", "Creator", "Producer", "Executive Producer"].each do |job|
        it "includes #{job} on movies, shows, and episodes" do
          %w[Movie Show Episode].each do |type|
            expect(described_class.eligible?(record_type: type, kind: :crew, job_name: job)).to be(true)
          end
        end
      end

      ["Director of Photography", "Co-Producer", "Writer", "producer", nil].each do |job|
        it "excludes non-allowlisted job #{job.inspect}" do
          expect(described_class.eligible?(record_type: "Movie", kind: :crew, job_name: job)).to be(false)
        end
      end

      it "excludes season-level crew credits" do
        expect(described_class.eligible?(record_type: "Season", kind: :crew, job_name: "Director")).to be(false)
      end
    end
  end

  describe "#eligible?" do
    it "checks the role and source type stored on the credit" do
      eligible = described_class.new(source: source("Episode"), kind: :crew, job_name: "Director")
      guest = described_class.new(source: source("Episode"), kind: :cast)

      expect(eligible).to be_eligible
      expect(guest).not_to be_eligible
    end
  end
end
