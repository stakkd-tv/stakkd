require "rails_helper"

RSpec.describe UpdateMoviePopularitiesJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  describe "#perform" do
    it "publishes watchlist interest, watches, rewatches, corrections, and expiry from real activity" do
      movie = FactoryBot.create(:movie)
      user = FactoryBot.create(:user)
      history = Manage::History.new(user)
      started_at = Time.utc(2026, 12, 4, 12)

      travel_to(started_at) do
        user.watchlist!.add!(movie)
        described_class.perform_now
        expect(Movie.with_popularity.find(movie.id).popularity_score).to eq(1)
      end

      travel_to(started_at + 14.days) do
        history.add!(movie, consumed_at: Time.current)
        described_class.perform_now
        expect(Movie.with_popularity.find(movie.id).popularity_score).to eq(3.5)
        expect(user.watchlist!.stack_items.where(item: movie)).to be_empty
      end

      travel_to(started_at + 28.days) do
        history.add!(movie, consumed_at: Time.current)
        described_class.perform_now
        expect(Movie.with_popularity.find(movie.id).popularity_score).to eq(3.25)

        rewatch = user.history_items.where(item: movie).recently_consumed.first
        history.remove_entry!(rewatch.id)
      end

      travel_to(started_at + 28.days + 1.second) do
        described_class.perform_now
        expect(Movie.with_popularity.find(movie.id).popularity_score).to be_within(0.00001).of(1.75)
      end

      travel_to(started_at + 194.days) do
        described_class.perform_now
        expect(Movie.with_popularity.find(movie.id).popularity_score).to eq(0)
        expect(Popularity.find_by!(item: movie)).to have_attributes(next_refresh_at: nil)
      end
    end
  end
end
