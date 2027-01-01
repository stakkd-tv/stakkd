require "rails_helper"
require_relative "shared_examples/commentable"
require_relative "shared_examples/reportable"
require_relative "shared_examples/has_tracked_changes"
require_relative "shared_examples/rateable"
require_relative "shared_examples/has_imdb"
require_relative "shared_examples/has_galleries"
require_relative "shared_examples/history"
require_relative "shared_examples/routable"
require_relative "shared_examples/stackable"

RSpec.describe Episode, type: :model do
  describe "associations" do
    it { should belong_to(:season) }
    it { should have_many(:guest_stars).class_name("CastMember") }
    it { should have_many(:crew_members).dependent(:destroy) }
    it { should have_many(:collection_items).dependent(:destroy) }
    it { should have_many(:history_items).dependent(:destroy) }
    it { should have_one(:show).through(:season) }
  end

  describe "validations" do
    subject { FactoryBot.create(:episode) }
    it { should validate_presence_of(:translated_name) }
    it { should validate_presence_of(:original_name) }
    it { should validate_uniqueness_of(:number).scoped_to([:season_id]) }
    it { should validate_numericality_of(:number).is_greater_than_or_equal_to(1) }
    it { should validate_inclusion_of(:episode_type).in_array(Episode::TYPES) }
    it { should validate_numericality_of(:runtime).is_greater_than_or_equal_to(0) }
  end

  it_behaves_like "a model with galleries", :episode, [:backgrounds, :videos]

  it_behaves_like "a model that can be added to history" do
    let(:record) { FactoryBot.create(:episode, original_air_date: Date.today) }
    let(:tracking_items) { [record] }
    let(:release_date) { record.original_air_date }
    let(:status_items) { [record, record.season, record.show] }
  end

  describe "after_save :set_season_premiere_date" do
    it "attributes the episode edit and resulting premiere dates to their own records" do
      episode = FactoryBot.create(:episode)
      season = episode.season
      show = season.show
      user = FactoryBot.create(:user)
      original_date = episode.original_air_date
      new_date = original_date + 1.day

      CatalogAudit::Attribution.with_actor(user:) { episode.update!(original_air_date: new_date) }

      {episode => "original_air_date", season => "premiere_date", show => "premiere_date"}.each do |record, field|
        timeline = PaperTrail::Version.where(catalog_record_type: record.class.polymorphic_name,
          catalog_record_id: record.id, whodunnit: user.id.to_s)
        expect(timeline.count).to eq(1)
        expect(timeline.first).to have_attributes(item_type: record.class.polymorphic_name, item_id: record.id)
        expect(timeline.first.changeset.keys).to eq([field])
        expect(timeline.first.changeset.fetch(field).map(&:to_s)).to eq([original_date.to_s, new_date.to_s])
      end
    end

    context "when episode is the first episode in the season" do
      it "sets the seasons premiere date" do
        show = FactoryBot.create(:show)
        specials = show.seasons.first
        expect(specials.premiere_date).to be_nil
        episode = FactoryBot.create(:episode, season: specials, original_air_date: Date.today)
        expect(specials.premiere_date).to eq episode.original_air_date
      end
    end

    context "when episode is not the first episode in the season" do
      it "does not set the seasons premiere date" do
        show = FactoryBot.create(:show)
        specials = show.seasons.first
        expect(specials.premiere_date).to be_nil
        episode = FactoryBot.create(:episode, number: 1, season: specials, original_air_date: Date.today)
        expect(specials.premiere_date).to eq episode.original_air_date
        FactoryBot.create(:episode, number: 2, season: specials, original_air_date: Date.tomorrow)
        expect(specials.premiere_date).to eq episode.original_air_date
      end
    end
  end

  it_behaves_like "a model with tracked changes", :episode, :overview, "Updated episode overview"

  it_behaves_like "a commentable model", :episode

  it_behaves_like "a reportable model" do
    let(:reportable) { FactoryBot.create(:episode) }
  end

  describe "before_destroy :reset_season_premiere_date" do
    context "when episode is the first episode in the season" do
      it "resets the seasons premiere date" do
        show = FactoryBot.create(:show)
        specials = show.seasons.first
        expect(specials.premiere_date).to be_nil
        episode = FactoryBot.create(:episode, season: specials, original_air_date: Date.today)
        expect(specials.premiere_date).to eq episode.original_air_date
        episode.destroy
        expect(specials.premiere_date).to be_nil
      end
    end

    context "when episode is not the first episode in the season" do
      it "does not set the seasons premiere date" do
        show = FactoryBot.create(:show)
        specials = show.seasons.first
        expect(specials.premiere_date).to be_nil
        episode = FactoryBot.create(:episode, number: 1, season: specials, original_air_date: Date.today)
        expect(specials.premiere_date).to eq episode.original_air_date
        episode2 = FactoryBot.create(:episode, number: 2, season: specials, original_air_date: Date.tomorrow)
        expect(specials.premiere_date).to eq episode.original_air_date
        episode2.destroy
        expect(specials.premiere_date).to eq episode.original_air_date
      end
    end
  end

  describe ".ordered" do
    it "returns the seasons in order of number" do
      episode2 = FactoryBot.create(:episode, number: 2)
      episode1 = FactoryBot.create(:episode, number: 1)
      expect(Episode.ordered).to eq [episode1, episode2]
    end
  end

  describe ".nested" do
    it "returns the episodes with the number" do
      episode1 = FactoryBot.create(:episode, number: 1)
      FactoryBot.create(:episode, number: 2)
      expect(Episode.nested(1)).to eq [episode1]
    end
  end

  describe ".released" do
    it "returns only released episodes" do
      released = FactoryBot.create(:episode, original_air_date: Time.current)
      FactoryBot.create(:episode, original_air_date: nil)
      FactoryBot.create(:episode, original_air_date: Time.current + 1.day)
      expect(Episode.released).to eq [released]
    end
  end

  it_behaves_like "a model with imdb_id", Episode

  describe "#to_s" do
    it "returns the translated_name" do
      episode = Episode.new(translated_name: "Test Episode")
      expect(episode.to_s).to eq "Test Episode"
    end
  end

  describe "#to_param" do
    it "returns the episode number as a string" do
      expect(Episode.new(number: 2).to_param).to eq "2"
    end
  end

  describe "#next_episode" do
    it "returns the next episode" do
      season = FactoryBot.create(:season)
      episode = FactoryBot.create(:episode, season: season, number: 1)
      next_episode = FactoryBot.create(:episode, season: season, number: 2)
      expect(episode.next_episode).to eq next_episode
    end

    it "returns nil when there is no next episode" do
      season = FactoryBot.create(:season)
      episode = FactoryBot.create(:episode, season: season, number: 1)
      expect(episode.next_episode).to be_nil
    end
  end

  describe "#previous_episode" do
    it "returns the previous episode" do
      season = FactoryBot.create(:season)
      episode = FactoryBot.create(:episode, season: season, number: 2)
      previous_episode = FactoryBot.create(:episode, season: season, number: 1)
      expect(episode.previous_episode).to eq previous_episode
    end

    it "returns nil when there is no previous episode" do
      season = FactoryBot.create(:season)
      episode = FactoryBot.create(:episode, season: season, number: 1)
      expect(episode.previous_episode).to be_nil
    end
  end

  it_behaves_like "a routable model" do
    let(:record) { FactoryBot.create(:episode) }
    let(:ordered_related_records) { [record.show, record.season, record] }
    let(:route_name) { "show_season_episode" }
    let(:related_records) { {show: record.show, season: record.season, episode: record} }
    let(:records_for_polymorphic_paths) { {show_id: record.show, season_id: record.season, id: record} }
    let(:records_for_polymorphic_paths_with_full_id) { {show_id: record.show, season_id: record.season, episode_id: record} }
  end

  describe "#directors" do
    context "when the episode has a director" do
      it "returns the directors" do
        director = FactoryBot.build(:crew_member, job: FactoryBot.build(:job, name: Job::DIRECTOR))
        episode = FactoryBot.create(:episode, crew_members: [director])
        expect(episode.directors).to eq [director]
      end
    end

    context "when the episode does not have a director" do
      it "returns an empty array" do
        episode = FactoryBot.create(:episode)
        expect(episode.directors).to eq []
      end
    end
  end

  describe "#writers" do
    context "when the episode has a writer" do
      it "returns the writers" do
        writer = FactoryBot.build(:crew_member, job: FactoryBot.build(:job, name: Job::WRITER))
        episode = FactoryBot.create(:episode, crew_members: [writer])
        expect(episode.writers).to eq [writer]
      end
    end

    context "when the episode does not have a writer" do
      it "returns an empty array" do
        episode = FactoryBot.create(:episode)
        expect(episode.writers).to eq []
      end
    end
  end

  describe "#year" do
    it "returns the year of the release date" do
      episode = FactoryBot.create(:episode, original_air_date: Date.new(2022, 1, 1))
      expect(episode.year).to eq 2022
    end

    it "returns nil when the release date is nil" do
      episode = FactoryBot.create(:episode, original_air_date: nil)
      expect(episode.year).to be_nil
    end
  end

  describe "#seasons_first_episode?" do
    it "returns true or false depending on the episode's position in the season" do
      season = FactoryBot.create(:season)
      episode1 = FactoryBot.create(:episode, number: 2, season:)
      episode2 = FactoryBot.create(:episode, number: 1, season:)
      expect(episode1.seasons_first_episode?).to be_falsey
      expect(episode2.seasons_first_episode?).to be_truthy
    end
  end

  describe "#released?" do
    it "returns true when the release date is in the past" do
      episode = FactoryBot.create(:episode, original_air_date: Date.yesterday)
      expect(episode.released?).to be true
    end

    it "returns true when the release date is today" do
      episode = FactoryBot.create(:episode, original_air_date: Date.today)
      expect(episode.released?).to be true
    end

    it "returns false when the release date is in the future" do
      episode = FactoryBot.create(:episode, original_air_date: Date.tomorrow)
      expect(episode.released?).to be false
    end
  end

  describe "#release_date" do
    it "returns the episodes air date" do
      episode = FactoryBot.create(:episode, original_air_date: Date.today)
      expect(episode.release_date).to eq episode.original_air_date
    end
  end

  it_behaves_like "a stackable model" do
    let(:item) { FactoryBot.create(:episode) }
  end

  Episode::TYPES.each do |type|
    describe "##{type}?" do
      it "returns true when the episode type matches" do
        episode = Episode.new(episode_type: type)
        expect(episode.send("#{type}?")).to be_truthy
      end

      it "returns false when the episode type does not match" do
        episode = Episode.new(episode_type: Episode::TYPES.reject { |t| t == type }.sample)
        expect(episode.send("#{type}?")).to be_falsey
      end
    end
  end

  it_behaves_like "a rateable model" do
    let(:item) { FactoryBot.create(:episode) }

    it "does not combine different media types with the same numeric ID" do
      movie = FactoryBot.create(:movie)
      episode = FactoryBot.create(:episode, id: movie.id)
      FactoryBot.create(:rating, item: movie, score: 9)
      FactoryBot.create(:rating, item: episode, score: 3)

      expect(Movie.with_rating_summary.find(movie.id).average_rating).to eq(9)
      expect(Episode.with_rating_summary.find(episode.id).average_rating).to eq(3)
    end
  end
end
