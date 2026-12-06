require "rails_helper"

RSpec.describe CatalogAudit::FieldChanges do
  describe ".for" do
    it "keeps recorded country names readable after the alternative name is removed" do
      name = FactoryBot.create(:alternative_name)
      previous_country = name.country
      country = FactoryBot.create(:country, translated_name: "France")
      name.update!(country:)
      change = PaperTrail::Version.find_by!(item: name, event: "update")
      name.destroy!
      previous_country.update!(translated_name: "Renamed country")

      expect(described_class.for(change)).to contain_exactly(
        have_attributes(field: "country_id", label: "Country", before: "United Kingdom", after: "France")
      )
      removal = PaperTrail::Version.find_by!(item: name, event: "destroy")
      expect(described_class.for(removal)).to include(
        have_attributes(field: "country_id", label: "Country", before: "France", after: nil)
      )
    end
  end

  describe "#changes" do
    def fields_for(version)
      described_class.new(version).changes.to_h { |change| [change.field, [change.label, change.before, change.after]] }
    end

    it "falls back to the reference ID when an event has no saved label" do
      version = PaperTrail::Version.new(item_type: "Movie", object_changes: {"country_id" => [nil, 42]})

      expect(fields_for(version)).to eq("country_id" => ["Country", nil, 42])
    end

    it "keeps dates, amounts and runtimes as stored" do
      movie = FactoryBot.create(:movie, budget: 1000)
      movie.update!(budget: BigDecimal("1234567.8912"), runtime: 0)
      version = PaperTrail::Version.find_by!(item: movie, event: "update")

      expect(fields_for(version)).to include(
        "budget" => ["Budget", "1000.0", "1234567.8912"],
        "runtime" => ["Runtime", 100, 0]
      )

      episode = FactoryBot.create(:episode, original_air_date: Date.new(2026, 3, 6))
      episode.update!(original_air_date: Date.new(2026, 4, 15))
      air_date = PaperTrail::Version.find_by!(item: episode, event: "update")
      expect(fields_for(air_date).fetch("original_air_date")).to eq(
        ["Original air date", "2026-03-06", "2026-04-15"]
      )
    end

    it "keeps contributor text intact and omits internal fields" do
      overview = "<script>let value = 1;</script>\n\n#{'Long text. ' * 100}"
      version = PaperTrail::Version.new(item_type: "Show", object_changes: {
        "overview" => ["  ", overview], "id" => [nil, 42], "title_kebab" => ["old", "new"],
        "type" => ["series", "documentary"], "imdb_id" => [nil, "tt123"]
      })

      expect(fields_for(version)).to eq(
        "overview" => ["Overview", "  ", overview],
        "type" => ["Type", "series", "documentary"],
        "imdb_id" => ["Imdb", nil, "tt123"]
      )
    end

    it "returns no field changes for a version without a changeset" do
      expect(described_class.for(PaperTrail::Version.new)).to be_empty
    end

    it "humanizes new fields and uses saved labels for new references" do
      version = PaperTrail::Version.new(item_type: "Movie", object_changes: {
        "restoration_notes" => [nil, "Restored in 4K"], "studio_id" => [12, 34], "tag_id" => [nil, 56]
      }, reference_labels: {"studio_id" => {"34" => "New studio"}, "tag_id" => {"56" => "Restoration"}})

      expect(fields_for(version)).to eq(
        "restoration_notes" => ["Restoration notes", nil, "Restored in 4K"],
        "studio_id" => ["Studio", 12, "New studio"],
        "tag_id" => ["Keyword", nil, "Restoration"]
      )
    end
  end
end
