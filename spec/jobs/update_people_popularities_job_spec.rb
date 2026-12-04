require "rails_helper"

RSpec.describe UpdatePeoplePopularitiesJob, type: :job do
  describe "#perform" do
    it "processes only pending people across batches and leaves title work alone" do
      stub_const("UpdatePopularitiesJob::BATCH_SIZE", 2)
      pending_people = FactoryBot.create_list(:person, 3)
      idle_person = FactoryBot.create(:person)
      idle = Popularity.find_by!(item: idle_person)
      idle.update!(next_refresh_at: 1.hour.ago)
      movie = FactoryBot.create(:movie)
      movie_popularity = Popularity.find_by!(item: movie)
      movie_popularity.update!(score: 3, requested_revision: 1)
      pending_people.each { |person| FactoryBot.create(:cast_member, person:, record: movie) }

      described_class.perform_now

      expect(Person.with_popularity.where(id: pending_people).map(&:popularity_score)).to eq([3, 3, 3])
      expect(Popularity.pending).to contain_exactly(movie_popularity)
      expect(idle.reload.calculated_at).to be_nil
    end

    it "updates a person when a title publishes and returns them to zero after the final credit is removed" do
      person = FactoryBot.create(:person)
      credit = FactoryBot.create(:cast_member, person:)
      movie = credit.record
      FactoryBot.create(:popularity_contribution, item: movie, activity_at: 14.days.ago)
      Popularities::PublishTitleScore.new(movie).call

      described_class.perform_now
      popularity = Popularity.find_by!(item: person)
      expect(popularity).to have_attributes(score: 1.5, next_refresh_at: nil)

      credit.destroy!
      described_class.perform_now

      expect(popularity.reload.score).to eq(0)
      expect(Popularity.pending).not_to include(popularity)
    end
  end
end
