require "rails_helper"

RSpec.describe CatalogAudit::Timeline do
  include ActiveSupport::Testing::TimeHelpers

  describe ".for" do
    it "combines the record's own edits with removed associated content" do
      movie = FactoryBot.create(:movie)
      other_movie = FactoryBot.create(:movie)
      name = FactoryBot.create(:alternative_name, record: movie)
      FactoryBot.create(:alternative_name, record: other_movie)

      movie.update!(overview: "Updated overview")
      name.destroy!

      expect(described_class.for(movie).map { |version| [version.item_type, version.item_id, version.event] })
        .to contain_exactly(["Movie", movie.id, "create"], ["Movie", movie.id, "update"],
          ["AlternativeName", name.id, "create"], ["AlternativeName", name.id, "destroy"])
    end

    it "keeps show, season, and episode histories separate" do
      episode = FactoryBot.create(:episode)
      season = episode.season
      show = season.show
      guest_star = FactoryBot.create(:cast_member, record: episode)
      season_regular = FactoryBot.create(:cast_member, record: season)

      expect(described_class.for(show).pluck(:item_type, :item_id).uniq).to eq([["Show", show.id]])
      expect(described_class.for(season).pluck(:item_type, :item_id).uniq)
        .to contain_exactly(["Season", season.id], ["CastMember", season_regular.id])
      expect(described_class.for(episode).pluck(:item_type, :item_id).uniq)
        .to contain_exactly(["Episode", episode.id], ["CastMember", guest_star.id])
    end

    it "returns the same membership events once from either side" do
      franchise = FactoryBot.create(:franchise)
      movie = FactoryBot.create(:movie)
      show = FactoryBot.create(:show)
      movie_item = FactoryBot.create(:franchise_item, franchise:, record: movie)
      show_item = FactoryBot.create(:franchise_item, franchise:, record: show)
      movie_item.destroy!

      franchise_events = described_class.for(franchise).select { |version| version.item_type == "FranchiseItem" }
      movie_events = described_class.for(movie).select { |version| version.item_type == "FranchiseItem" }
      show_events = described_class.for(show).select { |version| version.item_type == "FranchiseItem" }

      expect(movie_events.map { |version| [version.item_id, version.event] })
        .to eq([[movie_item.id, "destroy"], [movie_item.id, "create"]])
      expect(show_events.map { |version| [version.item_id, version.event] }).to eq([[show_item.id, "create"]])
      expect(franchise_events.map(&:id)).to contain_exactly(*movie_events.map(&:id), *show_events.map(&:id))
    end

    it "paginates newest first and breaks timestamp ties by version ID" do
      now = Time.current.change(usec: 0)
      movie = travel_to(now - 2.minutes) { FactoryBot.create(:movie) }
      travel_to(now) do
        movie.update!(overview: "First at the same time")
        movie.update!(overview: "Second at the same time")
      end
      travel_to(now - 1.minute) { movie.update!(overview: "Earlier timestamp, higher ID") }

      first_page = described_class.for(movie, page: 1, per_page: 2)
      second_page = described_class.for(movie, page: 2, per_page: 2)

      expect(first_page.total_entries).to eq(4)
      expect(first_page.map { |version| version.changeset.fetch("overview").last })
        .to eq(["Second at the same time", "First at the same time"])
      expect(second_page.map { |version| version.changeset.fetch("overview").last })
        .to eq(["Earlier timestamp, higher ID", "This is an overview"])
    end

    it "returns an empty page for an unsaved record" do
      expect(described_class.for(Movie.new)).to be_empty
    end

    it "returns an empty page for a pre-audit record" do
      movie = PaperTrail.request(enabled: false) { FactoryBot.create(:movie) }

      expect(described_class.for(movie)).to be_empty
    end
  end
end
