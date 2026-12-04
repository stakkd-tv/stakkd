require "rails_helper"

RSpec.describe Popularities::TitleContributions do
  describe "#sync!" do
    it "marks the title pending only when a contribution changes" do
      movie = FactoryBot.create(:movie)
      user = FactoryBot.create(:user)
      timestamp = 1.day.ago.change(usec: 0)
      capture_class = Class.new(described_class) do
        define_method(:activity_at) { |_| timestamp }
      end
      capture = capture_class.new(user_id: user.id, item_type: "Movie", item_id: movie.id)
      popularity = Popularity.find_by!(item: movie)

      expect { capture.sync!(:rating, :collection) }.to change { popularity.reload.requested_revision }.by(1)
      expect { capture.sync!(:rating, :collection) }.not_to change { popularity.reload.requested_revision }
    end
  end
end
