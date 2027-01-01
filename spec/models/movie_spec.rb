require "rails_helper"
require_relative "shared_examples/commentable"
require_relative "shared_examples/reportable"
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

RSpec.describe Movie, type: :model do
  describe "associations" do
    it { should belong_to(:country) }
    it { should belong_to(:language) }
    it { should have_many(:alternative_names).dependent(:destroy) }
    it { should have_many(:cast_members).dependent(:destroy) }
    it { should have_many(:crew_members).dependent(:destroy) }
    it { should have_many(:genre_assignments).dependent(:destroy) }
    it { should have_many(:genres).through(:genre_assignments) }
    it { should have_many(:keyword_taggings).dependent(:destroy) }
    it { should have_many(:company_assignments).dependent(:destroy) }
    it { should have_many(:companies).through(:company_assignments) }
    it { should have_many(:releases).dependent(:destroy) }
    it { should have_many(:taglines).dependent(:destroy) }
    it { should have_many(:collection_items).dependent(:destroy) }
    it { should have_many(:history_items).dependent(:destroy) }
    it { should have_one(:franchise_item).dependent(:destroy) }
    it { should have_one(:franchise).through(:franchise_item) }
  end

  describe "dependent collection records" do
    it "cleans up custom formats when the underlying title is destroyed" do
      user = FactoryBot.create(:user)
      movie = FactoryBot.create(:movie, :with_release_date)
      manager = Manage::Collection.new(user)
      manager.add!(movie, formats: ["VHS"])
      movie.destroy!
      expect(user.collection_items).to be_empty
      expect(user.collection_formats).to be_empty
    end
  end

  describe "validations" do
    it { should validate_presence_of(:translated_title) }
    it { should validate_presence_of(:original_title) }
    it { should validate_presence_of(:runtime) }
    it { should validate_presence_of(:revenue) }
    it { should validate_presence_of(:budget) }
    it { should validate_inclusion_of(:status).in_array(Movie::STATUSES) }
  end

  it_behaves_like "a model with galleries", :movie, [:posters, :backgrounds, :logos, :videos]

  it_behaves_like "a model with popularity"

  it_behaves_like "a model that can be added to history" do
    let(:record) { FactoryBot.create(:movie, :with_release_date) }
    let(:tracking_items) { [record] }
    let(:release_date) { record.release_date }
    let(:status_items) { [record] }
  end

  describe "before_validation :denormalize_release_date" do
    context "when there is a release" do
      it "sets release_date from release" do
        uk = FactoryBot.create(:country, code: "UK")
        cert_uk = FactoryBot.create(:certification, country: uk)
        movie = FactoryBot.create(:movie, country: uk)
        release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
        movie.save # This line isn't needed due to callback on release model, but will keep for clarity
        expect(movie.release_date).to eq release.date
      end

      context "when the movie is part of a franchise (has a franchise item)" do
        it "updates the date stored on the franchise item" do
          uk = FactoryBot.create(:country, code: "UK")
          cert_uk = FactoryBot.create(:certification, country: uk)
          movie = FactoryBot.create(:movie, country: uk)
          release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
          franchise_item = FactoryBot.create(:franchise_item, record: movie)
          # Reload release to clear its associated movie's in-memory association cache.
          # This ensures movie.franchise_item is queried from the DB rather than returning
          # the nil cached prior to franchise_item creation. This should not cause any real
          # world problems as Rails fetches fresh records on every request.
          release.reload
          expect(franchise_item.reload.date).to eq Date.today
          membership_history = PaperTrail::Version.where(item: franchise_item)
          expect { release.update!(date: Date.tomorrow) }.not_to change { membership_history.count }
          expect(franchise_item.reload.date).to eq Date.tomorrow
        end
      end
    end

    context "when there is no release" do
      it "does not set a release date" do
        movie = FactoryBot.create(:movie)
        movie.save
        expect(movie.release_date).to be_nil
      end
    end
  end

  describe "destroy" do
    it "marks credited people pending for popularity change when the title and its credits are removed" do
      credit = FactoryBot.create(:cast_member)
      movie = credit.record
      person_popularity = Popularity.find_by!(item_type: "Person", item_id: credit.person_id)

      expect { movie.destroy! }.to change { person_popularity.reload.requested_revision }.by(1)
      expect(CastMember.exists?(credit.id)).to be(false)
    end
  end

  it_behaves_like "a model with tracked changes", :movie, :overview, "Edited overview" do
    it "skips a change that fails validation" do
      expect { expect(record.update(status: "invalid")).to be(false) }.not_to change { versions.count }
      expect(record.reload.status).to eq("released")
    end

    it "excludes rating changes and poster uploads from audit storage" do
      user = FactoryBot.create(:user)
      released_movie = FactoryBot.create(:movie, :with_release_date)

      expect {
        Manage::Ratings.new(user).set!(released_movie, score: 8)
      }.not_to change(PaperTrail::Version, :count)

      expect {
        File.open(Rails.root.join("spec/support/assets/300x450.png")) do |image|
          released_movie.posters.attach(io: image, filename: "poster.png", content_type: "image/png")
        end
      }.not_to change(PaperTrail::Version, :count)
      expect(released_movie.posters).to be_attached
    end
  end

  it_behaves_like "a commentable model", :movie

  it_behaves_like "a reportable model" do
    let(:reportable) { FactoryBot.create(:movie) }
  end

  it_behaves_like "a slugified model", :movie, :translated_title

  it_behaves_like "a model with imdb_id", Movie

  describe "#slug=" do
    it "sets the title_kebab" do
      movie = Movie.new
      movie.slug = "test"
      expect(movie.title_kebab).to eq "test"
    end
  end

  describe "#to_s" do
    it "returns the translated title" do
      expect(Movie.new(translated_title: "Test name").to_s).to eq "Test name"
    end
  end

  it_behaves_like "a routable model" do
    let(:record) { FactoryBot.create(:movie) }
    let(:ordered_related_records) { [record] }
    let(:route_name) { "movie" }
    let(:related_records) { {movie: record} }
    let(:records_for_polymorphic_paths) { {id: record} }
    let(:records_for_polymorphic_paths_with_full_id) { {movie_id: record} }
  end

  describe "#tagline" do
    it "returns the first tagline ordered by position" do
      movie = FactoryBot.create(:movie)
      FactoryBot.create(:tagline, record: movie, tagline: "Tagline 1")
      tagline2 = FactoryBot.create(:tagline, record: movie, tagline: "Tagline 2")
      tagline2.insert_at(1)
      expect(movie.tagline).to eq "Tagline 2"
    end

    it "returns nil when there are no taglines" do
      movie = FactoryBot.create(:movie)
      expect(movie.tagline).to be_nil
    end
  end

  describe "#release" do
    it "returns nil when there are no releases" do
      movie = FactoryBot.create(:movie)
      expect(movie.release).to be_nil
    end

    it "returns nil when there is no theatrical or digital release for the country" do
      uk = FactoryBot.create(:country, code: "UK")

      us = FactoryBot.create(:country, code: "US")
      cert_us = FactoryBot.create(:certification, country: us)

      movie = FactoryBot.create(:movie, country: uk)
      FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_us)
      FactoryBot.create(:release, movie:, type: Release::DIGITAL, certification: cert_us)
      expect(movie.release).to be_nil
    end

    it "returns the digital when there is no theatrical release for the country" do
      uk = FactoryBot.create(:country, code: "UK")
      cert_uk = FactoryBot.create(:certification, country: uk)

      us = FactoryBot.create(:country, code: "US")
      cert_us = FactoryBot.create(:certification, country: us)

      movie = FactoryBot.create(:movie, country: uk)
      FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_us)
      release = FactoryBot.create(:release, movie:, type: Release::DIGITAL, certification: cert_uk)
      expect(movie.release).to eq release
    end

    it "returns the theatrical release for the country when a digital release has the same date" do
      uk = FactoryBot.create(:country, code: "UK")
      cert_uk = FactoryBot.create(:certification, country: uk)

      us = FactoryBot.create(:country, code: "US")
      cert_us = FactoryBot.create(:certification, country: us)

      movie = FactoryBot.create(:movie, country: uk)
      FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_us)
      date = Date.new(2025, 6, 21)
      FactoryBot.create(:release, movie:, type: Release::DIGITAL, certification: cert_uk, date:)
      release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date:)
      expect(movie.release).to eq release
    end

    it "returns the first created release when dates and types match" do
      movie = FactoryBot.create(:movie)
      certification = FactoryBot.create(:certification, country: movie.country)
      date = Date.new(2025, 6, 21)

      release = FactoryBot.create(:release, movie:, certification:, date:)
      FactoryBot.create(:release, movie:, certification:, date:)

      expect(movie.release).to eq release
    end

    it "returns the first release when there is both a theatrical and digital release" do
      uk = FactoryBot.create(:country, code: "UK")
      cert_uk = FactoryBot.create(:certification, country: uk)

      movie = FactoryBot.create(:movie, country: uk)
      FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.tomorrow)
      release = FactoryBot.create(:release, movie:, type: Release::DIGITAL, certification: cert_uk, date: Date.today)
      expect(movie.release).to eq release
    end
  end

  describe "#release_dates_for_country" do
    it "returns the release dates for that country ordered by date" do
      uk = FactoryBot.create(:country, code: "UK")
      cert_uk = FactoryBot.create(:certification, country: uk)

      us = FactoryBot.create(:country, code: "US")
      cert_us = FactoryBot.create(:certification, country: us)

      movie = FactoryBot.create(:movie, country: uk)
      FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_us)
      release1 = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.new(2022, 2, 1))
      release2 = FactoryBot.create(:release, movie:, type: Release::DIGITAL, certification: cert_uk, date: Date.new(2022, 1, 1))
      expect(movie.release_dates_for_country).to eq [release2, release1]
    end
  end

  describe "#directors" do
    context "when the movie has a director" do
      it "returns the directors" do
        director = FactoryBot.build(:crew_member, job: FactoryBot.build(:job, name: Job::DIRECTOR))
        movie = FactoryBot.create(:movie, crew_members: [director])
        expect(movie.directors).to eq [director]
      end
    end

    context "when the movie does not have a director" do
      it "returns an empty array" do
        movie = FactoryBot.create(:movie)
        expect(movie.directors).to eq []
      end
    end
  end

  describe "#year" do
    it "returns the year of the release date" do
      uk = FactoryBot.create(:country, code: "UK")
      cert_uk = FactoryBot.create(:certification, country: uk)
      movie = FactoryBot.create(:movie, country: uk)
      release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
      movie.save # This line isn't needed due to callback on release model, but will keep for clarity
      expect(movie.year).to eq release.date.year
    end

    it "returns nil when the release date is nil" do
      movie = FactoryBot.create(:movie)
      expect(movie.year).to be_nil
    end
  end

  describe "#released?" do
    it "returns true when the release date is in the past" do
      movie = FactoryBot.create(:movie, :with_release_date, date_for_release: Date.yesterday)
      expect(movie.released?).to be true
    end

    it "returns true when the release date is today" do
      movie = FactoryBot.create(:movie, :with_release_date, date_for_release: Date.today)
      expect(movie.released?).to be true
    end

    it "returns false when the release date is in the future" do
      movie = FactoryBot.create(:movie, :with_release_date, date_for_release: Date.tomorrow)
      expect(movie.released?).to be false
    end
  end

  it_behaves_like "a stackable model" do
    let(:item) { FactoryBot.create(:movie) }
  end

  it_behaves_like "a rateable model" do
    let(:item) { FactoryBot.create(:movie) }

    it "supports joins, SQL sorting at full precision and pagination without inflating votes" do
      first = FactoryBot.create(:movie)
      second = FactoryBot.create(:movie)
      unrated = FactoryBot.create(:movie)
      genres = [FactoryBot.create(:genre, name: "Drama"), FactoryBot.create(:genre, name: "Mystery")]
      [first, second, unrated].each do |movie|
        genres.each { |genre| FactoryBot.create(:genre_assignment, record: movie, genre:) }
      end
      [8, 8, 9].each { |score| FactoryBot.create(:rating, item: first, score:) }
      [8, 9, 8, 8].each { |score| FactoryBot.create(:rating, item: second, score:) }

      movies = Movie.with_rating_summary.joins(:genres).distinct
        .order("average_rating DESC NULLS LAST, movies.id ASC")
      expect(movies.map(&:id)).to eq([first.id, second.id, unrated.id])
      expect(movies.map(&:ratings_count)).to eq([3, 4, 0])
      page = movies.paginate(page: 2, per_page: 1)
      expect(page.total_entries).to eq(3)
      expect(page.map(&:id)).to eq([second.id])
    end
  end

  it_behaves_like "a model with tracked keywords", :movie
end
