require "rails_helper"

RSpec.describe CatalogAudit::Entries do
  describe CatalogAudit::Entries::Entry do
    describe "#icon" do
      {"Created" => "plus", "Added" => "plus", "Deleted" => "minus", "Removed" => "minus", "Updated" => "pencil-simple"}.each do |action, icon|
        it "uses the #{icon} icon for #{action} entries" do
          entry = described_class.new(id: 1, contributor: "System", timestamp: Time.current,
            action:, subject: "movie", summary: "#{action} movie", changes: [])

          expect(entry.icon).to eq(icon)
        end
      end
    end
  end

  describe ".for" do
    it "groups fields from one edit into one entry and keeps the page metadata" do
      movie = FactoryBot.create(:movie)
      user = FactoryBot.create(:user, username: "CatalogEditor", private: true)
      CatalogAudit::Attribution.with_actor(user:) do
        movie.update!(translated_title: "New title", overview: "New overview")
      end
      version = PaperTrail::Version.find_by!(item: movie, event: "update")

      page = described_class.for(movie, per_page: 1)
      entry = page.sole

      expect(page).to have_attributes(current_page: 1, per_page: 1, total_entries: 2, next_page: 2)
      expect(entry).to have_attributes(id: version.id, contributor: "CatalogEditor", timestamp: version.created_at,
        action: "Updated", subject: "movie", summary: "Updated movie")
      expect(entry.changes.map { |change| [change.field, change.after] })
        .to contain_exactly(["translated_title", "New title"], ["overview", "New overview"])
      expect(described_class.for(movie, page: 2, per_page: 1).sole.summary).to eq("Created movie")
    end

    it "returns a paginated empty list when there are no entries" do
      page = described_class.for(Movie.new)

      expect(page).to be_empty
      expect(page).to have_attributes(current_page: 1, total_entries: 0)
    end
  end

  describe "#build_page" do
    def build_page(record)
      described_class.new(record).build_page(CatalogAudit::Timeline.for(record))
    end

    it "names the keyword on both addition and removal entries" do
      show = FactoryBot.create(:show)
      show.update!(keyword_list: ["Mystery"])
      show.update!(keyword_list: [])

      entries = build_page(show).select { |entry| entry.subject == "keyword" }
      expect(entries.map(&:summary)).to eq(["Removed keyword “Mystery”", "Added keyword “Mystery”"])
      expect(entries.map(&:contributor)).to eq(["System", "System"])
    end

    it "keeps an older keyword event readable when its label is missing" do
      show = FactoryBot.create(:show)
      show.update!(keyword_list: ["Mystery"])
      version = PaperTrail::Version.find_by!(item: show.keyword_taggings.sole, event: "create")
      version.update!(reference_labels: nil)

      expect(build_page(show).first).to have_attributes(summary: "Added keyword",
        changes: [have_attributes(field: "tag_id", before: nil, after: version.object_changes.fetch("tag_id").last)])
    end

    it "describes the same membership change from each record's perspective" do
      movie = FactoryBot.create(:movie, translated_title: "Alien")
      franchise = FactoryBot.create(:franchise, translated_title: "Alien franchise")
      user = FactoryBot.create(:user, username: "Alex")
      CatalogAudit::Attribution.with_actor(user:) do
        membership = FactoryBot.create(:franchise_item, franchise:, record: movie)
        membership.destroy!
      end
      movie.update!(translated_title: "Renamed movie")
      franchise.update!(translated_title: "Renamed franchise")

      movie_entries = build_page(movie).select { |entry| entry.subject == "franchise membership" }
      franchise_entries = build_page(franchise).select { |entry| entry.subject == "franchise membership" }

      expect(movie_entries.map(&:summary)).to eq([
        "Removed this movie from “Alien franchise”", "Added this movie to “Alien franchise”"
      ])
      expect(franchise_entries.map(&:summary)).to eq([
        "Removed “Alien” from this franchise", "Added “Alien” to this franchise"
      ])
      expect(movie_entries.map { |entry| [entry.id, entry.contributor, entry.timestamp] })
        .to eq(franchise_entries.map { |entry| [entry.id, entry.contributor, entry.timestamp] })
      expect(movie_entries.map(&:contributor)).to eq(["Alex", "Alex"])
    end

    it "distinguishes guest stars from season regulars" do
      episode = FactoryBot.create(:episode)
      season = episode.season
      FactoryBot.create(:cast_member, record: episode)
      FactoryBot.create(:cast_member, record: season)

      expect(build_page(episode).map(&:summary)).to include("Added guest star")
      expect(build_page(season).map(&:summary)).to include("Added season regular")
    end
  end
end
