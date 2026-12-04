require "rails_helper"

RSpec.describe Popularities::PublishPersonScore do
  describe "#call" do
    let(:person) { FactoryBot.create(:person) }
    let(:popularity) { Popularity.find_by!(item: person) }
    let(:at) { Time.utc(2026, 12, 4, 12) }

    it "sums distinct movie and show scores and excludes guest appearances" do
      movie = FactoryBot.create(:movie)
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show:)
      unrelated_episode = FactoryBot.create(:episode)
      FactoryBot.create(:cast_member, person:, record: movie)
      FactoryBot.create(:crew_member, person:, record: movie, job: FactoryBot.create(:job, name: "Director"))
      FactoryBot.create(:cast_member, person:, record: season)
      FactoryBot.create(:cast_member, person:, record: unrelated_episode)
      FactoryBot.create(:popularity, item: movie, score: "3.125001")
      FactoryBot.create(:popularity, item: show, score: "2.5")
      FactoryBot.create(:popularity, item: Show.find(Season.where(id: unrelated_episode.season_id).pick(:show_id)), score: 99)
      revision = popularity.requested_revision

      expect(described_class.new(person).call(at:)).to have_attributes(
        score: BigDecimal("5.625001"), calculated_at: at, processed_revision: revision,
        calculation_version: Popularities::Rules::CALCULATION_VERSION, next_refresh_at: nil
      )
      expect(Person.with_popularity.find(person.id).popularity_score).to eq(BigDecimal("5.625001"))
      expect(Popularity.pending).not_to include(popularity)
    end

    it "publishes zero after removing the last credit" do
      credit = FactoryBot.create(:cast_member, person:)
      FactoryBot.create(:popularity, item: credit.record, score: 3)
      publisher = described_class.new(person)
      publisher.call(at:)
      credit.destroy!

      expect(publisher.call(at: at + 1.second)).to have_attributes(
        score: 0, next_refresh_at: nil, processed_revision: popularity.reload.requested_revision
      )
    end

    it "uses a title's newly published score without applying decay a second time" do
      credit = FactoryBot.create(:cast_member, person:)
      movie = credit.record
      FactoryBot.create(:popularity_contribution, item: movie, activity_at: at - 14.days)

      Popularities::PublishTitleScore.new(movie).call(at:)
      expect(described_class.new(person).call(at: at + 1.day).score).to eq(1.5)
    end
  end
end
