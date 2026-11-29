require "rails_helper"

RSpec.describe Popularities::Decay do
  let(:now) { Time.utc(2026, 11, 29, 12) }
  subject(:decay) { described_class.new(at: now) }

  def days_ago(days) = now - days * 86_400

  describe "#initialize" do
    it "requires an explicit calculation timestamp" do
      expect { described_class.new(at: nil) }.to raise_error(ArgumentError, /Calculation time/)
    end
  end

  describe "#valid_time?" do
    it "accepts activity at or before the calculation time" do
      expect(decay.valid_time?(now)).to be(true)
      expect(decay.valid_time?(days_ago(1))).to be(true)
    end

    it "rejects unknown and future activity times" do
      expect(decay.valid_time?(nil)).to be(false)
      expect(decay.valid_time?(now + 1)).to be(false)
    end

    it "requires dates to be converted explicitly rather than guessing a timezone" do
      expect { decay.valid_time?(Date.new(2026, 11, 29)) }
        .to raise_error(ArgumentError, /convert dates/)
    end
  end

  describe "#contribution" do
    it "gives today's activity its full weight" do
      expect(decay.contribution(weight: 3, activity_at: now)).to eq(3)
    end

    it "halves the contribution every fourteen days" do
      expect(decay.contribution(weight: 3, activity_at: days_ago(14))).to eq(1.5)
      expect(decay.contribution(weight: 3, activity_at: days_ago(28))).to eq(0.75)
    end

    it "decays smoothly between whole days" do
      contribution = decay.contribution(weight: 3, activity_at: days_ago(7))
      expect(contribution.to_f).to be_within(0.000001).of(2.121320344)
    end

    it "expires exactly at 180 days, but not a second before" do
      expect(decay.contribution(weight: 3, activity_at: days_ago(180) + 1)).to be > 0
      expect(decay.contribution(weight: 3, activity_at: days_ago(180))).to eq(0)
      expect(decay.contribution(weight: 3, activity_at: days_ago(181))).to eq(0)
    end

    it "ignores unknown and future activity times" do
      expect(decay.contribution(weight: 3, activity_at: nil)).to eq(0)
      expect(decay.contribution(weight: 3, activity_at: now + 1)).to eq(0)
    end

    it "uses elapsed time regardless of the timestamp's UTC offset" do
      same_instant = now.getlocal("+05:30")
      expect(decay.contribution(weight: 3, activity_at: same_instant)).to eq(3)
    end

    it "requires dates to be converted explicitly rather than guessing a timezone" do
      expect { decay.contribution(weight: 3, activity_at: Date.new(2026, 11, 29)) }
        .to raise_error(ArgumentError, /convert dates/)
    end
  end
end
