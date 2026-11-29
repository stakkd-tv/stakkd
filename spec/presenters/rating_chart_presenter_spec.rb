require "rails_helper"

RSpec.describe RatingChartPresenter, type: :presenter do
  let(:record) { FactoryBot.build_stubbed(:show) }
  let(:presenter) { described_class.new(record) }

  describe "#initialize" do
    it "uses the supplied record to determine the chart's items" do
      season = FactoryBot.build_stubbed(:season)

      expect(described_class.new(season).item_name).to eq("Episode")
    end
  end

  describe "#item_name" do
    subject { presenter.item_name }

    context "when the record is a show" do
      it { should eq "Season" }
    end

    context "when the record is a season" do
      let(:record) { FactoryBot.build_stubbed(:season) }

      it { should eq "Episode" }
    end
  end

  describe "#title" do
    subject { presenter.title }

    context "when the record is a show" do
      it { should eq "Season ratings" }
    end

    context "when the record is a season" do
      let(:record) { FactoryBot.build_stubbed(:season) }

      it { should eq "Episode ratings" }
    end
  end

  describe "#rated?" do
    subject { presenter.rated? }

    context "when the record is a show" do
      let(:record) { FactoryBot.create(:show) }

      context "when a numbered season has a rating" do
        before do
          FactoryBot.create(:rating, item: FactoryBot.create(:season, show: record))
        end

        it { should be true }
      end

      context "when numbered seasons have no ratings" do
        before { FactoryBot.create(:season, show: record) }

        it { should be false }
      end

      context "when only the show and Specials have ratings" do
        before do
          FactoryBot.create(:rating, item: record)
          FactoryBot.create(:rating, item: record.seasons.find_by!(number: 0))
        end

        it { should be false }
      end
    end

    context "when the record is a season" do
      let(:record) { FactoryBot.create(:season) }

      context "when an episode has a rating" do
        before do
          FactoryBot.create(:rating, item: FactoryBot.create(:episode, season: record))
        end

        it { should be true }
      end

      context "when there are no episodes" do
        it { should be false }
      end

      context "when episodes have no ratings" do
        before do
          FactoryBot.create(:episode, season: record)
          FactoryBot.create(:rating, item: record)
        end

        it { should be false }
      end
    end
  end

  describe "#points" do
    context "when the record is a show" do
      let(:show) { FactoryBot.create(:show) }
      let(:presenter) { described_class.new(show) }

      it "orders numbered seasons, keeps unrated positions and excludes Specials" do
        third = FactoryBot.create(:season, show:, number: 3, translated_name: "The Return")
        first = FactoryBot.create(:season, show:, number: 1)
        FactoryBot.create(:season, show:, number: 2, translated_name: "Season 2")
        FactoryBot.create(:rating, item: third, score: 9)
        FactoryBot.create(:rating, item: show.seasons.find_by!(number: 0), score: 10)

        expect(presenter.points.map { |point| point[:number] }).to eq([1, 2, 3])
        expect(presenter.points.first).to eq(
          number: 1, title: "Season 1", average: nil, count: 0,
          path: show_season_path(first, show_id: show)
        )
        expect(presenter.points.last).to eq(
          number: 3, title: "Season 3 · The Return", average: 9.0, count: 1,
          path: show_season_path(third, show_id: show)
        )
      end

      it "averages direct votes including private users, independently of show and episode votes" do
        season = FactoryBot.create(:season, show:)
        [7, 8, 10].each do |score|
          FactoryBot.create(:rating, item: season, score:, user: FactoryBot.create(:user, private: score == 10))
        end
        FactoryBot.create(:rating, item: show, score: 1)
        FactoryBot.create(:rating, item: FactoryBot.create(:episode, season:), score: 2)
        FactoryBot.create(:rating, item: FactoryBot.create(:season), score: 3)

        expect(presenter.points.first[:average]).to be_within(0.000001).of(25.0 / 3)
        expect(presenter.points.first[:count]).to eq(3)
        expect(presenter.points.size).to eq(1)
      end

      it "returns no points when only Specials or the show itself has votes" do
        FactoryBot.create(:rating, item: show, score: 8)
        FactoryBot.create(:rating, item: show.seasons.first, score: 9)

        expect(presenter.points).to be_empty
      end
    end

    context "when the record is a season" do
      let(:season) { FactoryBot.create(:season) }
      let(:presenter) { described_class.new(season) }

      it "includes the full ordered episode range, with a single rated item beyond the list's first batch" do
        (SeasonsController::EPISODES_PER_PAGE + 1).downto(1) do |number|
          FactoryBot.create(:episode, season:, number:, translated_name: "Episode #{number}")
        end
        episode = season.episodes.find_by!(number: SeasonsController::EPISODES_PER_PAGE + 1)
        FactoryBot.create(:rating, item: episode, score: 8)
        FactoryBot.create(:rating, item: season, score: 1)
        FactoryBot.create(:rating, item: FactoryBot.create(:episode), score: 2)

        expect(presenter.points.map { |point| point[:number] }).to eq((1..episode.number).to_a)
        expect(presenter.points[0...-1]).to all(include(average: nil, count: 0))
        expect(presenter.points.last).to eq(
          number: episode.number, title: "Episode #{episode.number}", average: 8.0, count: 1,
          path: show_season_episode_path(episode, season_id: season, show_id: season.show)
        )
      end

      it "charts Specials episodes on their own season page" do
        specials = season.show.seasons.find_by!(number: 0)
        episode = FactoryBot.create(:episode, season: specials)
        FactoryBot.create(:rating, item: episode, score: 7)

        point = described_class.new(specials).points.first
        expect(point).to include(average: 7.0, count: 1)
        expect(point[:path]).to eq(show_season_episode_path(episode, season_id: specials, show_id: season.show))
        expect(presenter.points).to be_empty
      end

      it "retains gaps between rated episodes" do
        first, middle, last = (1..3).map { |number| FactoryBot.create(:episode, season:, number:) }
        FactoryBot.create(:rating, item: first, score: 6)
        FactoryBot.create(:rating, item: last, score: 9)

        expect(presenter.points.map { |point| point[:average] }).to eq([6.0, nil, 9.0])
        expect(presenter.points[1][:number]).to eq(middle.number)
      end

      it "retains entirely unrated episodes and returns no points for an empty season" do
        expect(presenter.points).to be_empty

        FactoryBot.create(:episode, season:)
        unrated = described_class.new(season)
        expect(unrated.points).to contain_exactly(include(average: nil, count: 0))
      end

      it "reflects replacement and removal on the next listing" do
        episode = FactoryBot.create(:episode, season:)
        rating = FactoryBot.create(:rating, item: episode, score: 8)
        expect(presenter.points.first[:average]).to eq(8.0)

        rating.update!(score: 6)
        expect(described_class.new(season).points.first).to include(average: 6.0, count: 1)

        rating.destroy!
        updated = described_class.new(season)
        expect(updated.points.first).to include(average: nil, count: 0)
      end

      it "retrieves and reuses all point summaries in one query without loading individual votes" do
        episodes = (1..3).map { |number| FactoryBot.create(:episode, season:, number:) }
        episodes.each { |episode| FactoryBot.create(:rating, item: episode) }
        queries = []
        track_query = ->(_name, _start, _finish, _id, payload) {
          queries << payload[:sql] if payload[:sql].start_with?("SELECT")
        }

        ActiveSupport::Notifications.subscribed(track_query, "sql.active_record") do
          expect(presenter.points.size).to eq(3)
          expect(presenter.points.map { |point| point[:count] }).to eq([1, 1, 1])
        end

        expect(queries.size).to eq(1)
      end
    end
  end
end
