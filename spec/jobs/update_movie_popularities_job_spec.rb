require "rails_helper"

RSpec.describe UpdateMoviePopularitiesJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  describe "#perform" do
    it "processes only pending or due movies, once each across batches" do
      freeze_time do
        stub_const("UpdateMoviePopularitiesJob::BATCH_SIZE", 2)
        pending = FactoryBot.create(:popularity, requested_revision: 1)
        due = FactoryBot.create(:popularity, next_refresh_at: Time.current)
        both = FactoryBot.create(:popularity, requested_revision: 1, next_refresh_at: Time.current)
        future = FactoryBot.create(:popularity, next_refresh_at: 1.minute.from_now)
        idle = FactoryBot.create(:popularity)
        show = FactoryBot.create(:popularity, item: FactoryBot.create(:show), requested_revision: 1)
        published = []
        allow(Popularities::PublishMovieScore).to receive(:new).and_wrap_original do |build, movie|
          published << movie.id
          build.call(movie)
        end

        described_class.perform_now

        expect(published).to contain_exactly(pending.item_id, due.item_id, both.item_id)
        expect([pending, due, both].map { |row| row.reload.calculated_at }).to all(eq(Time.current))
        expect([future, idle, show].map { |row| row.reload.calculated_at }).to all(be_nil)
      end
    end

    it "reports a failure, continues with other movies, and retries pending work on the next run" do
      failed = FactoryBot.create(:popularity, requested_revision: 1)
      other = FactoryBot.create(:popularity, requested_revision: 1)
      error = RuntimeError.new("calculation failed")
      attempts = 0
      allow(Rails.error).to receive(:report)
      allow(Popularities::PublishMovieScore).to receive(:new).and_wrap_original do |build, movie|
        if movie.id == failed.item_id
          attempts += 1
          raise error if attempts == 1
        end
        build.call(movie)
      end

      described_class.perform_now

      expect(Rails.error).to have_received(:report).with(error, hash_including(context: {movie_id: failed.item_id}))
      expect(Popularity.pending).to contain_exactly(failed)
      expect(other.reload.processed_revision).to eq(1)

      described_class.perform_now

      expect(Popularity.pending).to be_empty
    end
  end
end
