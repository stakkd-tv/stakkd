require "rails_helper"

RSpec.describe Popularities::Activity do
  let(:source) { Popularities::Source.new(item_type: "Movie", item_id: 1) }
  let(:now) { Time.utc(2026, 11, 29, 12) }

  describe "#initialize" do
    it "preserves the supplied activity evidence and defaults to active" do
      activity = described_class.new(source:, user_id: 42, signal: :rating, activity_at: now)

      expect(activity.to_h).to eq(source:, user_id: 42, signal: :rating, activity_at: now, active: true)
    end

    it "preserves inactive evidence with an unknown timestamp" do
      activity = described_class.new(source:, user_id: 42, signal: :watchlist, activity_at: nil, active: false)

      expect(activity.to_h).to include(activity_at: nil, active: false)
    end

    it "rejects unknown signals" do
      expect { described_class.new(source:, user_id: 1, signal: :like, activity_at: now) }
        .to raise_error(ArgumentError, /Unknown popularity signal/)
    end

    it "requires an identified user" do
      expect { described_class.new(source:, user_id: nil, signal: :rating, activity_at: now) }
        .to raise_error(ArgumentError, /user ID/)
    end

    it "requires an explicit boolean eligibility value" do
      [nil, 0, "false"].each do |active|
        expect { described_class.new(source:, user_id: 1, signal: :rating, activity_at: now, active:) }
          .to raise_error(ArgumentError, /Active must be true or false/)
      end
    end

    it "rejects season viewing evidence" do
      season = Popularities::Source.new(item_type: "Season", item_id: 1, show_id: 1)
      expect { described_class.new(source: season, user_id: 1, signal: :viewing, activity_at: now) }
        .to raise_error(ArgumentError, /movie, show, or episode/)
    end

    it "accepts episode viewing already rolled up to a show" do
      show = Popularities::Source.new(item_type: "Show", item_id: 1)
      activity = described_class.new(source: show, user_id: 1, signal: :viewing, activity_at: now)

      expect(activity.source).to eq(show)
    end

    it "accepts episode viewing evidence" do
      episode = Popularities::Source.new(item_type: "Episode", item_id: 2, show_id: 1)
      activity = described_class.new(source: episode, user_id: 1, signal: :viewing, activity_at: now)

      expect(activity.source).to eq(episode)
    end
  end
end
