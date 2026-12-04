require "rails_helper"

RSpec.describe UpdateTitlePopularitiesJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  describe "#perform" do
    it "processes only pending or due items, once each across batches" do
      freeze_time do
        stub_const("UpdateTitlePopularitiesJob::BATCH_SIZE", 2)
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

        described_class.new.perform(Movie)

        eligible = [pending, due, both, *more_due, *more_pending]
        expect(published).to match_array(eligible.map(&:item_id))
        expect(eligible.map { |row| row.reload.calculated_at }).to all(eq(Time.current))
        expect([future, idle, show].map { |row| row.reload.calculated_at }).to all(be_nil)
      end
    end

    it "reports a failure, continues with other items, and retries pending work on the next run" do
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

      described_class.new.perform(Movie)

      expect(Rails.error).to have_received(:report).with(error, hash_including(context: {item_type: "Movie", item_id: failed.item_id}))
      expect(attempts).to eq(1)
      expect(Popularity.pending).to contain_exactly(failed)
      expect(other.reload.processed_revision).to eq(1)

      described_class.new.perform(Movie)

      expect(Popularity.pending).to be_empty
    end
  end
end
