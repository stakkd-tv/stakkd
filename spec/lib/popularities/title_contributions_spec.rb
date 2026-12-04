require "rails_helper"

RSpec.describe Popularities::TitleContributions do
  describe ".for_source" do
    {
      "Movie" => [nil, Popularities::MovieContributions],
      "Show" => [nil, Popularities::ShowContributions],
      "Season" => [3, Popularities::ShowContributions],
      "Episode" => [3, Popularities::ShowContributions]
    }.each do |type, (show_id, expected_class)|
      it "selects the contribution service for a #{type}" do
        source = Popularities::Source.new(item_type: type, item_id: 2, show_id:)

        expect(described_class.for_source(source, user_id: 1)).to be_a(expected_class)
      end
    end
  end

  describe "#sync!" do
    it "marks the title pending only when a contribution changes" do
      movie = FactoryBot.create(:movie)
      user = FactoryBot.create(:user)
      timestamp = 1.day.ago.change(usec: 0)
      contributions_class = Class.new(described_class) do
        define_method(:activity_at) { |_| timestamp }
      end
      contributions = contributions_class.new(user_id: user.id, item_type: "Movie", item_id: movie.id)
      popularity = Popularity.find_by!(item: movie)

      expect { contributions.sync!(:rating, :collection) }.to change { popularity.reload.requested_revision }.by(1)
      expect { contributions.sync!(:rating, :collection) }.not_to change { popularity.reload.requested_revision }
    end
  end
end
