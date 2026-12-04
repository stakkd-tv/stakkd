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

    it "processes only pending or due movies, once each across batches" do
      freeze_time do
        stub_const("UpdateMoviePopularitiesJob::BATCH_SIZE", 2)
        pending = FactoryBot.create(:popularity, requested_revision: 1)
        due = FactoryBot.create(:popularity, next_refresh_at: Time.current)
        more_due = FactoryBot.create_list(:popularity, 2, next_refresh_at: Time.current)
        both = FactoryBot.create(:popularity, requested_revision: 1, next_refresh_at: Time.current)
        more_pending = FactoryBot.create_list(:popularity, 2, requested_revision: 1)
        future = FactoryBot.create(:popularity, next_refresh_at: 1.minute.from_now)
        idle = FactoryBot.create(:popularity)
        show = FactoryBot.create(:popularity, item: FactoryBot.create(:show), requested_revision: 1)
        published = []
        allow(Popularities::PublishTitleScore).to receive(:new).and_wrap_original do |build, movie|
          published << movie.id
          build.call(movie)
        end

        described_class.perform_now

        eligible = [pending, due, both, *more_due, *more_pending]
        expect(published).to match_array(eligible.map(&:item_id))
        expect(eligible.map { |row| row.reload.calculated_at }).to all(eq(Time.current))
        expect([future, idle, show].map { |row| row.reload.calculated_at }).to all(be_nil)
      end
    end

    it "reports a failure, continues with other movies, and retries pending work on the next run" do
      failed = FactoryBot.create(:popularity, requested_revision: 1, next_refresh_at: Time.current)
      other = FactoryBot.create(:popularity, requested_revision: 1)
      error = RuntimeError.new("calculation failed")
      attempts = 0
      allow(Rails.error).to receive(:report)
      allow(Popularities::PublishTitleScore).to receive(:new).and_wrap_original do |build, movie|
        if movie.id == failed.item_id
          attempts += 1
          raise error if attempts == 1
        end
        build.call(movie)
      end

      described_class.perform_now

      expect(Rails.error).to have_received(:report).with(error, hash_including(context: {movie_id: failed.item_id}))
      expect(attempts).to eq(1)
      expect(Popularity.pending).to contain_exactly(failed)
      expect(other.reload.processed_revision).to eq(1)

      described_class.perform_now

      expect(Popularity.pending).to be_empty
    end
  end
end
