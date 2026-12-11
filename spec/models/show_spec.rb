require "rails_helper"
require_relative "shared_examples/commentable"
require_relative "shared_examples/has_tracked_changes"
require_relative "shared_examples/has_tracked_keywords"
require_relative "shared_examples/has_popularity"
require_relative "shared_examples/rateable"
require_relative "shared_examples/slugify"
require_relative "shared_examples/has_imdb"
require_relative "shared_examples/has_galleries"
require_relative "shared_examples/history"
require_relative "shared_examples/routable"
require_relative "shared_examples/stackable"

RSpec.describe Show, type: :model do
  describe "associations" do
    it { should belong_to(:country) }
    it { should belong_to(:language) }
    it { should have_many(:alternative_names).dependent(:destroy) }
    it { should have_many(:season_regulars).class_name("CastMember").dependent(:destroy) }
    it { should have_many(:crew_members).dependent(:destroy) }
    it { should have_many(:content_ratings).dependent(:destroy) }
    it { should have_many(:genre_assignments).dependent(:destroy) }
    it { should have_many(:genres).through(:genre_assignments) }
    it { should have_many(:keyword_taggings).dependent(:destroy) }
    it { should have_many(:company_assignments).dependent(:destroy) }
    it { should have_many(:companies).through(:company_assignments) }
    it { should have_many(:taglines).dependent(:destroy) }
    it { should have_many(:seasons).dependent(:destroy) }
    it { should have_many(:ordered_seasons).class_name("Season") }
    it { should have_many(:seasons_without_specials).class_name("Season") }
    it { should have_many(:non_special_episodes).through(:seasons_without_specials) }
    it { should have_many(:episodes).through(:seasons) }
    it { should have_one(:franchise_item).dependent(:destroy) }
    it { should have_one(:franchise).through(:franchise_item) }
  end

  describe "validations" do
    it { should validate_presence_of(:translated_title) }
    it { should validate_presence_of(:original_title) }
    it { should validate_inclusion_of(:status).in_array(Show::STATUSES) }
    it { should validate_inclusion_of(:type).in_array(Show::TYPES) }
  end

  describe "callbacks" do
    describe "after_create :create_specials_season" do
      it "creates a new season related to the show with a season number of 0" do
        show = FactoryBot.build(:show)
        show.save!
        expect(show.seasons.count).to eq 1
        season = show.seasons.first
        expect(season.number).to eq 0
        expect(season.translated_name).to eq "Specials"
        expect(season.original_name).to eq "Specials"
      end
    end

    describe "after_save :update_franchise_item_date" do
      context "when the show has a franchise item" do
        it "updates the franchise item date" do
          show = FactoryBot.create(:show, :with_premiere_date, date_for_premiere: Date.today)
          franchise_item = FactoryBot.create(:franchise_item, record: show)
          expect(franchise_item.date).to eq show.premiere_date
          show.seasons_without_specials.first.update(premiere_date: Date.tomorrow)
          expect(franchise_item.reload.date).to eq Date.tomorrow
        end
      end
    end

    describe "after_save :denormalize_show_translated_title_on_seasons" do
      let(:show) { FactoryBot.create(:show, translated_title: "Original Title") }
      let!(:season1) { FactoryBot.create(:season, show:, number: 1) }

      context "when translated title changes" do
        it "denormalizes translated title on seasons" do
          season_history = PaperTrail::Version.where(item: season1)
          expect { show.update!(translated_title: "New Title") }.not_to change { season_history.count }
          expect(season1.reload.show_translated_title).to eq "New Title"
        end

        it "ensures seasons are loaded" do
          expect(Season).to receive(:where).with(show: show).and_call_original
          show.update(translated_title: "New Title")
        end
      end

      context "when translated title does not change" do
        it "does not attempt to update the seasons" do
          expect(Season).not_to receive(:where)
          show.update(original_title: "New Title")
        end
      end
    end
  end

  it_behaves_like "a model with tracked changes", :show, :overview, "Updated overview" do
    let(:destroy_catalog_record) do
      -> {
        # Season teardown loads its dependent associations.
        ActiveRecord::Associations::Preloader.new(records: [record], associations: :seasons).call
        record.seasons.each { |season| season.strict_loading!(false) }
        record.destroy!
      }
    end
  end

  it_behaves_like "a commentable model", :show do
    let(:destroy_discussed_record) do
      -> {
        # Season teardown loads its dependent associations.
        ActiveRecord::Associations::Preloader.new(records: [discussed_record], associations: :seasons).call
        discussed_record.seasons.each { |season| season.strict_loading!(false) }
        discussed_record.destroy!
      }
    end
  end

  describe "destroy" do
    it "marks season regulars pending when their show is destroyed" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show:)
      credit = FactoryBot.create(:cast_member, record: season)
      popularity = Popularity.find_by!(item_type: "Person", item_id: credit.person_id)
      # The existing season teardown loads its own dependent associations.
      ActiveRecord::Associations::Preloader.new(records: [show], associations: :seasons).call
      show.seasons.each { |record| record.strict_loading!(false) }

      expect { show.destroy! }.to change { popularity.reload.requested_revision }.by(1)
      expect(CastMember.exists?(credit.id)).to be(false)
    end
  end

  it_behaves_like "a slugified model", :show, :translated_title

  describe ".inheritance_column" do
    it "should be empty" do
      expect(Show.inheritance_column).to be_nil
    end
  end

  it_behaves_like "a model that can be added to history" do
    let(:record) { FactoryBot.create(:show, :with_premiere_date) }
    let!(:special_episode) { FactoryBot.create(:episode, season: record.ordered_seasons.first) }
    let!(:non_special_episode) { record.ordered_seasons.second.episodes.first }
    let!(:no_release_date) { FactoryBot.create(:episode, number: 2, season: non_special_episode.season, original_air_date: nil) }
    let!(:not_released) { FactoryBot.create(:episode, number: 3, season: non_special_episode.season, original_air_date: Time.current + 1.day) }
    let(:tracking_items) { [non_special_episode] }
    let(:release_date) { :raises }
    let(:status_items) { [record, *record.seasons] }
  end

  it_behaves_like "a model with galleries", :show, [:posters, :backgrounds, :logos, :videos]

  it_behaves_like "a model with popularity"

  it_behaves_like "a model with imdb_id", Show

  describe "#slug=" do
    it "sets the title_kebab" do
      show = Show.new
      show.slug = "test"
      expect(show.title_kebab).to eq "test"
    end
  end

  describe "#to_s" do
    it "returns the translated title" do
      expect(Show.new(translated_title: "Test name").to_s).to eq "Test name"
    end
  end

  it_behaves_like "a routable model" do
    let(:record) { FactoryBot.create(:show) }
    let(:ordered_related_records) { [record] }
    let(:route_name) { "show" }
    let(:related_records) { {show: record} }
    let(:records_for_polymorphic_paths) { {id: record} }
    let(:records_for_polymorphic_paths_with_full_id) { {show_id: record} }
  end

  describe "#tagline" do
    it "returns the first tagline ordered by position" do
      show = FactoryBot.create(:show)
      FactoryBot.create(:tagline, record: show, tagline: "Tagline 1")
      tagline2 = FactoryBot.create(:tagline, record: show, tagline: "Tagline 2")
      tagline2.insert_at(1)
      expect(show.tagline).to eq "Tagline 2"
    end

    it "returns nil when there are no taglines" do
      show = FactoryBot.create(:show)
      expect(show.tagline).to be_nil
    end
  end

  describe "#runtime" do
    it "calculates the runtime excluding special episodes" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show: show)
      FactoryBot.create(:episode, number: 1, season: season, runtime: 40)
      FactoryBot.create(:episode, number: 2, season: season, runtime: 20)
      FactoryBot.create(:episode, season: show.ordered_seasons.first, runtime: 30)
      expect(show.runtime).to eq 60
    end
  end

  describe "#cast_members" do
    it "returns season regulars" do
      show = FactoryBot.create(:show)
      regulars = [FactoryBot.create(:cast_member, record: show)]
      expect(show.cast_members).to eq regulars
    end
  end

  describe "#creators" do
    context "when the show has a creator" do
      it "returns the creator" do
        creator = FactoryBot.build(:crew_member, job: FactoryBot.build(:job, name: Job::CREATOR))
        show = FactoryBot.create(:show, crew_members: [creator])
        expect(show.creators).to eq [creator]
      end
    end

    context "when the show does not have a creator" do
      it "returns an empty array" do
        show = FactoryBot.create(:show)
        expect(show.creators).to eq []
      end
    end
  end

  describe "#year" do
    it "returns the year of the premiere date" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, number: 1, show:)
      episode = FactoryBot.create(:episode, season:, original_air_date: Date.today)
      expect(show.year).to eq episode.original_air_date.year
    end

    it "returns nil when there is no premiere date" do
      show = FactoryBot.create(:show)
      expect(show.year).to be_nil
    end
  end

  describe "#latest_season_number" do
    it "returns the latest season number" do
      show = FactoryBot.create(:show)
      FactoryBot.create(:season, number: 2, show:)
      expect(show.latest_season_number).to eq 2
    end

    it "returns 0 when there are no seasons" do
      show = FactoryBot.create(:show)
      show.seasons.includes(:season_regulars).destroy_all
      expect(show.reload.latest_season_number).to eq 0
    end
  end

  describe "#release_date" do
    it "returns the shows premiere_date" do
      show = FactoryBot.create(:show, :with_premiere_date)
      expect(show.release_date).to eq show.premiere_date
    end
  end

  describe "#released?" do
    it "returns true when the release date is in the past" do
      show = FactoryBot.create(:show, :with_premiere_date, date_for_premiere: Date.yesterday)
      expect(show.released?).to be true
    end

    it "returns true when the release date is today" do
      show = FactoryBot.create(:show, :with_premiere_date, date_for_premiere: Date.today)
      expect(show.released?).to be true
    end

    it "returns false when the release date is in the future" do
      show = FactoryBot.create(:show, :with_premiere_date, date_for_premiere: Date.tomorrow)
      expect(show.released?).to be false
    end
  end

  it_behaves_like "a stackable model" do
    let(:item) { FactoryBot.create(:show) }
  end

  it_behaves_like "a rateable model" do
    let(:item) { FactoryBot.create(:show) }

    it "keeps show, season and episode votes independent" do
      episode = FactoryBot.create(:episode)
      season = episode.season
      show = season.show
      [[show, 9], [season, 7], [episode, 5]].each do |item, score|
        FactoryBot.create(:rating, item:, score:)
      end

      expect(Show.with_rating_summary.find(show.id).average_rating).to eq(9)
      expect(Season.with_rating_summary.find(season.id).average_rating).to eq(7)
      expect(Episode.with_rating_summary.find(episode.id).average_rating).to eq(5)
    end
  end

  it_behaves_like "a model with tracked keywords", :show
end
