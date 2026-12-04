require "rails_helper"

module Manage
  RSpec.describe History do
    include ActiveSupport::Testing::TimeHelpers

    let(:user) { FactoryBot.create(:user) }
    let(:history) { History.new(user) }

    shared_context "with a released episode for popularity" do
      let(:show) { FactoryBot.create(:show) }
      let(:season) { FactoryBot.create(:season, show:) }
      let!(:episode) { FactoryBot.create(:episode, season:, original_air_date: Date.yesterday) }
    end

    it "preserves existing collection ownership and formats when history changes" do
      movie = FactoryBot.create(:movie, :with_release_date)
      entry = Collection.new(user).add!(movie, formats: ["VHS"]).first
      added_at = entry.reload.created_at

      history.add!(movie, consumed_at: Time.current)
      history.remove_all(movie)

      expect(user.history_items).to be_empty
      expect(user.collection_items).to contain_exactly(entry)
      expect(entry.reload.created_at).to eq(added_at)
      expect(CollectionItem.includes(:formats).find(entry.id).formats.map(&:name)).to eq(["VHS"])
    end

    describe "#add!" do
      let(:episode1) { item.ordered_episodes.first }
      let(:episode2) { item.ordered_episodes.second }
      let(:item) {
        FactoryBot.create(
          :season,
          episodes: [
            FactoryBot.build(:episode, number: 1, original_air_date: Date.today),
            FactoryBot.build(:episode, number: 2, original_air_date: Date.today)
          ]
        )
      }
      let(:consumed_at) { DateTime.new(2026, 1, 1, 10) }

      subject { history.add!(item, consumed_at:) }

      before do
        travel_to(Time.current)
      end

      it "adds viewing interest and keeps watchlist interest after fulfillment" do
        movie = FactoryBot.create(:movie)
        entry = user.watchlist!.add!(movie)
        watched_at = Time.current.change(usec: 0)

        history.add!(movie, consumed_at: watched_at)

        expect(StackItem.exists?(entry.id)).to be(false)
        expect(PopularityContribution.where(user:, item: movie)).to contain_exactly(
          have_attributes(signal: "viewing", active: true, activity_at: watched_at),
          have_attributes(signal: "watchlist", active: true, activity_at: entry.created_at)
        )
      end

      it "adds to the users history for each item" do
        subject
        expect(user.history_items.count).to eq 2
        first_item = user.history_items.first
        expect(first_item.item).to eq episode1
        expect(first_item.consumed_at).to eq consumed_at
        expect(first_item.created_at).to eq Time.current
        expect(first_item.updated_at).to eq Time.current
        second_item = user.history_items.second
        expect(second_item.item).to eq episode2
        expect(second_item.consumed_at).to eq consumed_at
        expect(second_item.created_at).to eq Time.current
        expect(second_item.updated_at).to eq Time.current
      end

      it "executes inserts in batches" do
        stub_const("Manage::History::BATCH_SIZE", 1)
        expect(HistoryItem).to receive(:insert_all!).with([
          {
            user_id: user.id,
            item_type: "Episode",
            item_id: episode1.id,
            consumed_at:,
            created_at: Time.current,
            updated_at: Time.current
          }
        ]).and_call_original
        expect(HistoryItem).to receive(:insert_all!).with([
          {
            user_id: user.id,
            item_type: "Episode",
            item_id: episode2.id,
            consumed_at:,
            created_at: Time.current,
            updated_at: Time.current
          }
        ]).and_call_original
        subject
        expect(user.history_items.count).to eq 2
      end

      it "removes any related items from the users watchlist" do
        FactoryBot.create(:stack_item, stack: user.watchlist, item: item)
        FactoryBot.create(:stack_item, stack: user.watchlist, item: item.show)
        FactoryBot.create(:stack_item, stack: user.watchlist) # For a different item
        subject
        expect(StackItem.count).to eq 1
      end

      context "when consumed_at is :release_date" do
        let(:consumed_at) { :release_date }
        let(:episode) { FactoryBot.create(:episode, original_air_date: Date.new(2026, 2, 2)) }
        let(:item) { episode.season }

        it "sets the consumed_at for each history item to the items release date" do
          subject
          expect(user.history_items.first.consumed_at).to eq episode.original_air_date
        end
      end

      context "when recording show activity" do
        include_context "with a released episode for popularity"

        %i[show season episode].each do |level|
          it "records parent show viewing when adding a #{level}" do
            watched_at = Time.current.change(usec: 0)

            history.add!(public_send(level), consumed_at: watched_at)

            expect(PopularityContribution.find_by!(user:, item: show, signal: "viewing"))
              .to have_attributes(active: true, activity_at: watched_at)
          end
        end
      end
    end

    describe "#remove_all" do
      subject { history.remove_all(item) }

      context "when item is a movie" do
        let(:item) { FactoryBot.create(:movie) }

        before do
          FactoryBot.create(:history_item, item:, user:)
          FactoryBot.create(:history_item, item:, user:)
          FactoryBot.create(:history_item, item:) # For another user
        end

        it "removes all history items for that user" do
          subject
          expect(user.history_items).to be_empty
          expect(HistoryItem.count).to eq 1
        end

        it "deactivates viewing and retains fulfilled watchlist interest" do
          movie = FactoryBot.create(:movie)
          user.watchlist!.add!(movie)
          history.add!(movie, consumed_at: 1.day.ago)

          history.remove_all(movie)

          expect(PopularityContribution.where(user:, item: movie)).to contain_exactly(
            have_attributes(signal: "viewing", active: false),
            have_attributes(signal: "watchlist", active: true)
          )
        end
      end

      context "when item is an episode" do
        let(:item) { FactoryBot.create(:episode) }

        before do
          FactoryBot.create(:history_item, item:, user:)
          FactoryBot.create(:history_item, item:, user:)
          FactoryBot.create(:history_item, item:) # For another user
        end

        it "removes all history items for that user" do
          subject
          expect(user.history_items).to be_empty
          expect(HistoryItem.count).to eq 1
        end
      end

      context "when item is a season" do
        let(:item) { FactoryBot.create(:season) }

        before do
          episode = FactoryBot.create(:episode, season: item)
          FactoryBot.create(:history_item, item: episode, user:)
          FactoryBot.create(:history_item, item: episode, user:)
          FactoryBot.create(:history_item, item: episode) # For another user
        end

        it "removes all history items for that user" do
          subject
          expect(user.history_items).to be_empty
          expect(HistoryItem.count).to eq 1
        end
      end

      context "when item is a show" do
        let(:item) { FactoryBot.create(:show) }

        before do
          season = FactoryBot.create(:season, show: item)
          episode = FactoryBot.create(:episode, season:)
          FactoryBot.create(:history_item, item: episode, user:)
          FactoryBot.create(:history_item, item: episode, user:)
          FactoryBot.create(:history_item, item: episode) # For another user
        end

        it "removes all history items for that user" do
          subject
          expect(user.history_items).to be_empty
          expect(HistoryItem.count).to eq 1
        end
      end

      context "when removing show activity" do
        include_context "with a released episode for popularity"

        %i[show season episode].each do |level|
          it "deactivates viewing when removing the last watch through a #{level}" do
            history.add!(episode, consumed_at: Time.current)
            contribution = PopularityContribution.find_by!(user:, item: show, signal: "viewing")

            expect { history.remove_all(public_send(level)) }.to change { contribution.reload.active }.from(true).to(false)
          end
        end
      end
    end

    describe "#remove_entry!" do
      it "restores the previous watch as the viewing contribution" do
        movie = FactoryBot.create(:movie)
        older = 2.days.ago.change(usec: 0)
        history.add!(movie, consumed_at: older)
        history.add!(movie, consumed_at: 1.day.ago)

        history.remove_entry!(user.history_items.where(item: movie).recently_consumed.first.id)

        expect(PopularityContribution.find_by!(user:, item: movie, signal: "viewing"))
          .to have_attributes(active: true, activity_at: older)
      end

      it "leaves another user's history entry alone" do
        entry = FactoryBot.create(:history_item)

        expect { history.remove_entry!(entry.id) }.to raise_error(ActiveRecord::RecordNotFound)
        expect(HistoryItem.exists?(entry.id)).to be(true)
      end

      context "when removing an episode watch" do
        include_context "with a released episode for popularity"

        it "deactivates parent show viewing after deleting the last watch" do
          history.add!(episode, consumed_at: Time.current)
          entry = user.history_items.find_by!(item: episode)
          contribution = PopularityContribution.find_by!(user:, item: show, signal: "viewing")

          expect { history.remove_entry!(entry.id) }.to change { contribution.reload.active }.from(true).to(false)
        end
      end
    end

    describe "#status_for" do
      subject { history.status_for(item) }

      context "when user is nil" do
        let(:user) { nil }
        let(:item) { FactoryBot.create(:movie) }

        it { should eq :none }
      end

      context "when item is a movie" do
        let(:item) { FactoryBot.create(:movie) }

        context "when item has not been added to history" do
          it { should eq :none }
        end

        context "when item has been added to history" do
          before do
            FactoryBot.create(:history_item, user:, item:)
          end

          it { should eq :completed }
        end
      end

      context "when item is an episode" do
        let(:item) { FactoryBot.create(:episode) }

        context "when item has not been added to history" do
          it { should eq :none }
        end

        context "when item has been added to history" do
          before do
            FactoryBot.create(:history_item, user:, item:)
          end

          it { should eq :completed }
        end
      end

      context "when item is a season" do
        let(:item) { FactoryBot.create(:season, :with_premiere_date) }
        let!(:episode1) { item.episodes.first }
        let!(:episode2) { FactoryBot.create(:episode, season: item, number: episode1.number + 1) }

        context "when no episodes have been completed" do
          it { should eq :none }
        end

        context "when item has been partially added to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :partial }
        end

        context "when an episode has been completed multiple times" do
          before do
            # Item completed the same amount of times as there are episodes, but only counted once
            FactoryBot.create(:history_item, user:, item: episode2)
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :partial }
        end

        context "when all episodes have been added to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode1)
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :completed }
        end
      end

      context "when item is a show" do
        let(:item) { FactoryBot.create(:show, :with_premiere_date) }
        let(:season) { item.ordered_seasons.last }
        let(:episode1) { season.episodes.first }
        let(:episode2) { FactoryBot.create(:episode, season:, number: episode1.number + 1) }

        context "when item has not been added to history" do
          it { should eq :none }
        end

        context "when item has been partially added to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :partial }
        end

        context "when an episode has been completed multiple times" do
          before do
            # Item completed the same amount of times as there are episodes, but only counted once
            FactoryBot.create(:history_item, user:, item: episode2)
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :partial }
        end

        context "when all episodes have been added to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode1)
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq :completed }
        end
      end
    end

    describe "#statuses_for" do
      subject { history.statuses_for(items) }

      context "when user is nil" do
        let(:user) { nil }
        let(:movie) { FactoryBot.create(:movie, :with_release_date) }
        let(:items) { [movie] }

        it { should eq({movie => :none}) }
      end

      context "when items are nil" do
        let(:items) { nil }

        it { should eq({}) }
      end

      context "when items is empty" do
        let(:items) { [] }

        it { should eq({}) }
      end

      context "with movies (atomic)" do
        let(:movie1) { FactoryBot.create(:movie, :with_release_date) }
        let(:movie2) { FactoryBot.create(:movie, :with_release_date) }
        let(:items) { [movie1, movie2] }

        context "when there is no history for the movies" do
          it { should eq({movie1 => :none, movie2 => :none}) }
        end

        context "when user has added some of the movies to history" do
          before do
            FactoryBot.create(:history_item, user:, item: movie1)
            FactoryBot.create(:history_item, user:, item: movie1)
          end

          it { should eq({movie1 => :completed, movie2 => :none}) }
        end

        context "when user has added all movies to history" do
          before do
            FactoryBot.create(:history_item, user:, item: movie1)
            FactoryBot.create(:history_item, user:, item: movie2)
          end

          it { should eq({movie1 => :completed, movie2 => :completed}) }
        end
      end

      context "with episodes (atomic)" do
        let(:episode1) { FactoryBot.create(:episode) }
        let(:episode2) { FactoryBot.create(:episode) }
        let(:items) { [episode1, episode2] }

        context "when there is no history for the episodes" do
          it { should eq({episode1 => :none, episode2 => :none}) }
        end

        context "when user has added some of the episodes to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode1)
            FactoryBot.create(:history_item, user:, item: episode1)
          end

          it { should eq({episode1 => :completed, episode2 => :none}) }
        end

        context "when user has added all episodes to history" do
          before do
            FactoryBot.create(:history_item, user:, item: episode1)
            FactoryBot.create(:history_item, user:, item: episode2)
          end

          it { should eq({episode1 => :completed, episode2 => :completed}) }
        end
      end

      context "with seasons (container)" do
        context "when there are no released episodes" do
          let(:season1) { FactoryBot.create(:season) }
          let(:season2) { FactoryBot.create(:season) }
          let(:items) { [season1, season2] }

          it { should eq({season1 => :none, season2 => :none}) }
        end

        context "when user has no history items for episodes in the season" do
          let(:season1) { FactoryBot.create(:season, :with_premiere_date) }
          let(:season2) { FactoryBot.create(:season, :with_premiere_date) }
          let(:items) { [season1, season2] }

          it { should eq({season1 => :none, season2 => :none}) }
        end

        context "when user has history items for some (not all) episodes in the season" do
          let(:season) { FactoryBot.create(:season, :with_premiere_date) }
          let(:episode1) { season.ordered_episodes.first }
          let(:episode2) { FactoryBot.create(:episode, season:, number: episode1.number + 1) }
          let(:items) { [season] }

          before do
            HistoryItem.create(user:, item: episode2)
            HistoryItem.create(user:, item: episode2)
          end

          it { should eq({season => :partial}) }
        end

        context "when user has history items for all released episodes in the season" do
          let(:season) { FactoryBot.create(:season, :with_premiere_date) }
          let(:episode1) { season.ordered_episodes.first }
          let(:episode2) { FactoryBot.create(:episode, season:, number: episode1.number + 1) }
          let(:items) { [season] }

          before do
            HistoryItem.create(user:, item: episode1)
            HistoryItem.create(user:, item: episode2)
          end

          it { should eq({season => :completed}) }
        end

        context "when evaluating multiple seasons with different statuses" do
          let(:season1) { FactoryBot.create(:season, :with_premiere_date) }
          let!(:episode) { FactoryBot.create(:episode, season: season1, number: 2) }
          let(:season2) { FactoryBot.create(:season, :with_premiere_date) }
          let(:season3) { FactoryBot.create(:season, :with_premiere_date) }
          let(:items) { [season1, season2, season3] }

          before do
            FactoryBot.create(:history_item, user:, item: season1.ordered_episodes.first)
            FactoryBot.create(:history_item, user:, item: season2.ordered_episodes.first)
          end

          it { should eq({season1 => :partial, season2 => :completed, season3 => :none}) }
        end
      end

      context "with shows (container)" do
        context "when there are no released episodes" do
          let(:show1) { FactoryBot.create(:show) }
          let(:show2) { FactoryBot.create(:show) }
          let(:items) { [show1, show2] }

          it { should eq({show1 => :none, show2 => :none}) }
        end

        context "when there are no history items for any episodes in the show" do
          let(:show1) { FactoryBot.create(:show, :with_premiere_date) }
          let(:show2) { FactoryBot.create(:show, :with_premiere_date) }
          let(:items) { [show1, show2] }

          it { should eq({show1 => :none, show2 => :none}) }
        end

        context "when user has completed some episodes across seasons" do
          let(:show) { FactoryBot.create(:show, :with_premiere_date) }
          let(:season1) { show.seasons_without_specials.ordered.first }
          let(:season2) { FactoryBot.create(:season, :with_premiere_date, show:, number: 2) }
          let(:items) { [show] }

          before do
            FactoryBot.create(:history_item, user:, item: season2.episodes.first)
          end

          it { should eq({show => :partial}) }
        end

        context "when user has completed all releases episodes" do
          let(:show) { FactoryBot.create(:show, :with_premiere_date) }
          let(:season1) { show.seasons_without_specials.ordered.first }
          let(:season2) { FactoryBot.create(:season, :with_premiere_date, show:, number: 2) }
          let(:items) { [show] }

          before do
            FactoryBot.create(:history_item, user:, item: season1.episodes.first)
            FactoryBot.create(:history_item, user:, item: season2.episodes.first)
          end

          it { should eq({show => :completed}) }
        end

        context "when evaluating multiple shows with mixed statuses" do
          let(:show1) { FactoryBot.create(:show, :with_premiere_date) }
          let!(:episode) { FactoryBot.create(:episode, season: show1.seasons_without_specials.ordered.first, number: 2) }
          let(:show2) { FactoryBot.create(:show, :with_premiere_date) }
          let(:show3) { FactoryBot.create(:show, :with_premiere_date) }
          let(:items) { [show1, show2, show3] }

          before do
            FactoryBot.create(:history_item, user:, item: show1.non_special_episodes.ordered.first)
            FactoryBot.create(:history_item, user:, item: show2.non_special_episodes.ordered.first)
          end

          it { should eq({show1 => :partial, show2 => :completed, show3 => :none}) }
        end
      end

      context "with a mix of different model types" do
        let(:movie) { FactoryBot.create(:movie, :with_release_date) }
        let(:episode) { FactoryBot.create(:episode) }
        let(:items) { [movie, episode] }

        before do
          FactoryBot.create(:history_item, user:, item: movie)
        end

        it { should eq({movie => :completed, episode => :none}) }
      end
    end
  end
end
