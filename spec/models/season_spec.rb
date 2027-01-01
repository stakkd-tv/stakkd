require "rails_helper"
require_relative "shared_examples/commentable"
require_relative "shared_examples/reportable"
require_relative "shared_examples/has_tracked_changes"
require_relative "shared_examples/rateable"
require_relative "shared_examples/has_galleries"
require_relative "shared_examples/history"
require_relative "shared_examples/routable"
require_relative "shared_examples/stackable"

RSpec.describe Season, type: :model do
  describe "associations" do
    it { should belong_to(:show) }
    it { should have_many(:season_regulars).class_name("CastMember").dependent(:destroy) }
    it { should have_many(:episodes).dependent(:destroy) }
    it { should have_many(:ordered_episodes) }
  end

  describe "validations" do
    subject { FactoryBot.create(:season) }
    it { should validate_presence_of(:translated_name) }
    it { should validate_presence_of(:original_name) }
    it { should validate_uniqueness_of(:number).scoped_to([:show_id]) }
    it { should validate_numericality_of(:number).is_greater_than_or_equal_to(0) }
  end

  it_behaves_like "a model that can be added to history" do
    let(:record) { FactoryBot.create(:season, :with_premiere_date) }
    let!(:episode) { record.episodes.first }
    let!(:no_release_date) { FactoryBot.create(:episode, number: 2, season: record, original_air_date: nil) }
    let!(:not_released) { FactoryBot.create(:episode, number: 3, season: record, original_air_date: Time.current + 1.day) }
    let(:tracking_items) { [episode] }
    let(:release_date) { :raises }
    let(:status_items) { [record, record.show, *record.episodes] }
  end

  it_behaves_like "a model with galleries", :season, [:posters, :videos]

  describe "callbacks" do
    describe "before_validation :denormalize_show_translated_title on :create" do
      context "when the season is being updated" do
        it "denormalizes the show translated title" do
          show = FactoryBot.create(:show, translated_title: "Original Title")
          season = FactoryBot.create(:season, show:, number: 1)
          expect(season.reload.show_translated_title).to eq("Original Title")
        end
      end
    end

    describe "after_save :set_show_premiere_date" do
      context "when the season is a special" do
        it "does not update the show premiere date" do
          show = FactoryBot.create(:show)
          specials = show.seasons.first
          expect(show.premiere_date).to be_nil
          FactoryBot.create(:episode, season: specials, original_air_date: Date.today)
          expect(show.premiere_date).to be_nil
        end
      end

      context "when the season is the first non-special season" do
        it "updates the show premiere date" do
          show = FactoryBot.create(:show)
          season = FactoryBot.create(:season, number: 1, show:)
          expect(show.premiere_date).to be_nil
          episode = FactoryBot.create(:episode, season:, original_air_date: Date.today)
          expect(show.premiere_date).to eq episode.original_air_date
        end
      end

      context "when the season is not the first non-special season" do
        it "does not update the premiere date" do
          show = FactoryBot.create(:show)
          season = FactoryBot.create(:season, number: 1, show:)
          expect(show.premiere_date).to be_nil
          episode = FactoryBot.create(:episode, season:, original_air_date: Date.today)
          expect(show.premiere_date).to eq episode.original_air_date

          season2 = FactoryBot.create(:season, number: 2, show:)
          FactoryBot.create(:episode, season: season2, original_air_date: Date.tomorrow)
          expect(show.premiere_date).to eq episode.original_air_date
        end
      end
    end
  end

  it_behaves_like "a model with tracked changes", :season, :translated_name, "Updated season name"

  it_behaves_like "a commentable model", :season

  it_behaves_like "a reportable model" do
    let(:reportable) { FactoryBot.create(:season) }
  end

  describe "destroy" do
    it "marks season regulars pending when their season is destroyed" do
      season = FactoryBot.create(:season)
      credit = FactoryBot.create(:cast_member, record: season)
      popularity = Popularity.find_by!(item_type: "Person", item_id: credit.person_id)

      expect { season.destroy! }.to change { popularity.reload.requested_revision }.by(1)
      expect(CastMember.exists?(credit.id)).to be(false)
    end
  end

  describe ".without_specials" do
    it "returns all seasons excluding special seasons ordered by number" do
      season2 = FactoryBot.create(:season, number: 2)
      season1 = FactoryBot.create(:season, number: 1)
      show_with_special = FactoryBot.create(:show)
      special = show_with_special.seasons.first
      expect(special).to be
      expect(special.number).to eq 0
      expect(Season.without_specials).to eq [season1, season2]
    end
  end

  describe ".ordered" do
    it "returns the seasons in order of number" do
      show = FactoryBot.create(:show)
      season2 = FactoryBot.create(:season, number: 2, show:)
      season1 = FactoryBot.create(:season, number: 1, show:)
      special = show.seasons.where(number: 0).first
      expect(Season.ordered).to eq [special, season1, season2]
    end
  end

  describe ".nested" do
    it "returns the seasons with the number" do
      season1 = FactoryBot.create(:season, number: 1)
      FactoryBot.create(:season, number: 2)
      expect(Season.nested(1)).to eq [season1]
    end
  end

  describe "#to_param" do
    it "returns the season number as a string" do
      expect(Season.new(number: 2).to_param).to eq "2"
    end
  end

  describe "#specials?" do
    context "when season number is 0" do
      it "returns true" do
        special = Season.new(number: 0)
        expect(special.specials?).to be true
      end
    end

    context "when the season number is not 0" do
      it "returns false" do
        season = Season.new(number: 1)
        expect(season.specials?).to be false
      end
    end
  end

  it_behaves_like "a routable model" do
    let(:record) { FactoryBot.create(:season) }
    let(:ordered_related_records) { [record.show, record] }
    let(:route_name) { "show_season" }
    let(:related_records) { {show: record.show, season: record} }
    let(:records_for_polymorphic_paths) { {show_id: record.show, id: record} }
    let(:records_for_polymorphic_paths_with_full_id) { {show_id: record.show, season_id: record} }
  end

  describe "#to_s" do
    it "returns the season number as a string" do
      expect(Season.new(number: 2, show_translated_title: "Testing").to_s).to eq "Testing - Season 2"
    end
  end

  describe "#runtime" do
    it "returns the sum of all episodes" do
      season = FactoryBot.create(:season)
      FactoryBot.create(:episode, number: 1, season:, runtime: 20)
      FactoryBot.create(:episode, number: 2, season:, runtime: 20)
      expect(season.runtime).to eq 40
    end

    it "returns 0 when no episodes" do
      season = FactoryBot.create(:season)
      expect(season.runtime).to eq 0
    end
  end

  describe "#next_season" do
    it "returns the next season" do
      season = FactoryBot.create(:season)
      next_season = FactoryBot.create(:season, number: season.number + 1, show: season.show)
      expect(season.next_season).to eq next_season
    end

    it "returns nil when there is no next season" do
      show = FactoryBot.create(:show)
      season = show.seasons.first
      expect(season.next_season).to be_nil
    end
  end

  describe "#previous_season" do
    it "returns the previous season" do
      show = FactoryBot.create(:show)
      special = show.seasons.first
      season = FactoryBot.create(:season, number: 1, show: show)
      expect(season.previous_season).to eq special
    end

    it "returns nil when there is no previous season" do
      show = FactoryBot.create(:show)
      season = show.seasons.first
      expect(season.previous_season).to be_nil
    end
  end

  describe "#year" do
    it "returns the year of the premiere date" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, number: 1, show:)
      episode = FactoryBot.create(:episode, season:, original_air_date: Date.today)
      expect(season.year).to eq episode.original_air_date.year
    end

    it "returns nil when there is no premiere date" do
      season = FactoryBot.create(:season)
      expect(season.year).to be_nil
    end
  end

  describe "#latest_episode_number" do
    it "returns the latest episode number" do
      season = FactoryBot.create(:season)
      FactoryBot.create(:episode, number: 2, season:)
      expect(season.latest_episode_number).to eq 2
    end

    it "returns 0 when there are no episodes" do
      season = FactoryBot.create(:season)
      expect(season.latest_episode_number).to eq 0
    end
  end

  describe "#released?" do
    it "returns true when the release date is in the past" do
      season = FactoryBot.create(:season, :with_premiere_date, date_for_premiere: Date.yesterday)
      expect(season.released?).to be true
    end

    it "returns true when the release date is today" do
      season = FactoryBot.create(:season, :with_premiere_date, date_for_premiere: Date.today)
      expect(season.released?).to be true
    end

    it "returns false when the release date is in the future" do
      season = FactoryBot.create(:season, :with_premiere_date, date_for_premiere: Date.tomorrow)
      expect(season.released?).to be false
    end
  end

  describe "#release_date" do
    it "returns the seasons premiere_date" do
      season = FactoryBot.create(:season, :with_premiere_date)
      expect(season.release_date).to eq season.premiere_date
    end
  end

  it_behaves_like "a stackable model" do
    let(:item) { FactoryBot.create(:season) }
  end

  it_behaves_like "a rateable model" do
    let(:item) { FactoryBot.create(:season) }

    it "includes direct ratings for Specials and their episodes" do
      show = FactoryBot.create(:show)
      specials = show.seasons.find_by!(number: 0)
      episode = FactoryBot.create(:episode, season: specials)
      FactoryBot.create(:rating, item: specials, score: 9)
      FactoryBot.create(:rating, item: episode, score: 6)

      expect(Season.with_rating_summary.find(specials.id).average_rating).to eq(9)
      expect(Episode.with_rating_summary.find(episode.id).average_rating).to eq(6)
      expect(Show.with_rating_summary.find(show.id).average_rating).to be_nil
    end
  end
end
