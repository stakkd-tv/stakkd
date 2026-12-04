require "rails_helper"

RSpec.describe Popularities::Source do
  describe ".for_item" do
    it "uses movies and shows as their own scoring titles" do
      movie = FactoryBot.create(:movie)
      show = FactoryBot.create(:show)

      expect(described_class.for_item(item_type: "Movie", item_id: movie.id).title_key).to eq(["Movie", movie.id])
      expect(described_class.for_item(item_type: "Show", item_id: show.id).title_key).to eq(["Show", show.id])
    end

    it "looks up the parent show for a season without loading its show association" do
      season = FactoryBot.create(:season).reload

      expect(described_class.for_item(item_type: "Season", item_id: season.id).title_key).to eq(["Show", season.show_id])
      expect(season.association(:show)).not_to be_loaded
    end

    it "maps regular and special episodes to the same show while preserving their episode IDs" do
      season = FactoryBot.create(:season)
      specials = Season.includes(:ordered_episodes).find_by!(show_id: season.show_id, number: 0)
      episodes = [FactoryBot.create(:episode, season:), FactoryBot.create(:episode, season: specials)]

      episodes.each do |episode|
        source = described_class.for_item(item_type: "Episode", item_id: episode.id)

        expect(source).to have_attributes(item_type: "Episode", item_id: episode.id)
        expect(source.title_key).to eq(["Show", season.show_id])
      end
    end

    it "rejects a season or episode whose parent cannot be resolved" do
      %w[Season Episode].each do |type|
        expect { described_class.for_item(item_type: type, item_id: 0) }
          .to raise_error(ArgumentError, /parent show ID/)
      end
    end
  end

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
