require "rails_helper"

RSpec.describe UpdateShowPopularitiesJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  describe "#perform" do
    it "publishes pending and due show scores while leaving movie work to its own job" do
      started_at = Time.utc(2026, 12, 4, 12)
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show:)
      FactoryBot.create(:episode, season:, original_air_date: started_at.to_date - 2)
      FactoryBot.create(:episode, season:, number: 2, original_air_date: started_at.to_date - 1)
      user = FactoryBot.create(:user)
      movie = FactoryBot.create(:movie)

      travel_to(started_at) do
        user.watchlist!.add!(show)
        user.watchlist!.add!(movie)
        Manage::History.new(user).add!(show, consumed_at: Time.current)

        described_class.perform_now

        expect(Show.with_popularity.find(show.id).popularity_score).to eq(4)
        expect(Popularity.find_by!(item: movie)).to have_attributes(score: 0, processed_revision: 0)
      end

      travel_to(started_at + 14.days) do
        described_class.perform_now

        expect(Show.with_popularity.find(show.id).popularity_score).to eq(2)
      end

      travel_to(started_at + 180.days) do
        described_class.perform_now

        expect(Popularity.find_by!(item: show)).to have_attributes(score: 0, next_refresh_at: nil)
      end
    end
  end
end
