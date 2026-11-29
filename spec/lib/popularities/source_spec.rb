require "rails_helper"

RSpec.describe Popularities::Source do
  describe "#initialize" do
    it "requires an item ID" do
      expect { described_class.new(item_type: "Movie", item_id: nil) }
        .to raise_error(ArgumentError, /item ID/)
    end

    it "requires an explicit parent show rather than confusing episode and show IDs" do
      expect { described_class.new(item_type: "Episode", item_id: 1) }
        .to raise_error(ArgumentError, /parent show ID/)
    end

    it "rejects unsupported source types" do
      expect { described_class.new(item_type: "Person", item_id: 1) }
        .to raise_error(ArgumentError, /Unsupported/)
    end
  end

  describe "#title_key" do
    it "keeps movies and shows distinct even when their IDs match" do
      movie = described_class.new(item_type: "Movie", item_id: 1)
      show = described_class.new(item_type: "Show", item_id: 1)
      expect(movie.title_key).to eq(["Movie", 1])
      expect(show.title_key).to eq(["Show", 1])
    end

    %w[Season Episode].each do |type|
      it "maps a #{type} to its parent show" do
        expect(described_class.new(item_type: type, item_id: 1, show_id: 20).title_key).to eq(["Show", 20])
      end
    end
  end
end
