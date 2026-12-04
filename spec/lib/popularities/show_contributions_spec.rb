require "rails_helper"

RSpec.describe Popularities::ShowContributions do
  include ActiveSupport::Testing::TimeHelpers

  let(:show) { FactoryBot.create(:show) }
  let(:user) { FactoryBot.create(:user, private: true) }
  let(:season) { FactoryBot.create(:season, show:) }
  let(:other_season) { FactoryBot.create(:season, show:, number: 2) }
  let(:episode) { FactoryBot.create(:episode, season:, original_air_date: Date.yesterday) }
  let(:other_episode) { FactoryBot.create(:episode, season: other_season, original_air_date: Date.yesterday) }
  let(:history) { Manage::History.new(user) }
  let(:ratings) { Manage::Ratings.new(user) }
  let(:collection) { Manage::Collection.new(user) }

  def contribution(signal)
    PopularityContribution.find_by!(user:, item: show, signal:)
  end

  def revision
    Popularity.find_by!(item: show).requested_revision
  end

  describe "#sync!" do
    it "counts bulk episode watches once and falls back to the previous watch across seasons" do
      episode
      other_episode

      freeze_time do
        older = 2.days.ago
        expect { history.add!(show, consumed_at: older) }.to change { revision }.by(1)
        expect(user.history_items.count).to eq(2)
        expect(user.history_items.pluck(:item_type).uniq).to eq(["Episode"])
        expect(contribution(:viewing)).to have_attributes(active: true, activity_at: older)

        history.add!(other_episode, consumed_at: Time.current)
        expect(contribution(:viewing).activity_at).to eq(Time.current)
        newest = user.history_items.recently_consumed.first
        history.remove_entry!(newest.id)
        expect(contribution(:viewing).activity_at).to eq(older)

        history.remove_all(season)
        expect(contribution(:viewing)).to be_active
        history.remove_all(show)
        expect(contribution(:viewing)).not_to be_active
      end
    end

    it "counts a directly watched special and ignores other shows and unknown watch dates" do
      specials = Season.includes(:ordered_episodes).find_by!(show:, number: 0)
      special = FactoryBot.create(:episode, season: specials)
      unrelated = FactoryBot.create(:episode)

      freeze_time do
        history.add!(special, consumed_at: 1.day.ago)
        history.add!(episode, consumed_at: nil)
        history.add!(unrelated, consumed_at: Time.current)

        expect(contribution(:viewing).activity_at).to eq(1.day.ago)
      end
    end

    it "keeps one rating contribution across the show and its descendants until the last rating is removed" do
      episode
      show.reload
      rating = ratings.set!(show, score: 7)

      travel 1.day do
        expect {
          ratings.set!(season.reload, score: 8)
          ratings.set!(episode, score: 9)
          ratings.remove!(show)
          ratings.remove!(season)
        }.not_to change { revision }
        expect(contribution(:rating)).to have_attributes(active: true, activity_at: rating.created_at)

        ratings.remove!(episode)
        expect(contribution(:rating)).not_to be_active
        replacement = ratings.set!(episode, score: 8)
        expect(contribution(:rating)).to have_attributes(active: true, activity_at: replacement.created_at)
      end
    end

    it "keeps ownership active while any episode in the show remains collected" do
      episode
      other_episode
      show.reload

      expect { collection.add!(show) }.to change { revision }.by(1)
      original = contribution(:collection).activity_at
      expect(user.collection_items.count).to eq(2)

      travel 1.day do
        expect { collection.remove_all!(season.reload) }.not_to change { revision }
        expect(contribution(:collection)).to have_attributes(active: true, activity_at: original)
        collection.remove_all!(other_episode)
        expect(contribution(:collection)).not_to be_active
        replacement = collection.add!(episode).first
        expect(contribution(:collection)).to have_attributes(active: true, activity_at: replacement.created_at)
      end
    end

    it "renews watchlist interest on every new placement and preserves it through partial removal and fulfillment" do
      watchlist = user.watchlist!
      watchlist.add!(show)

      travel 1.day do
        expect { watchlist.add!(season) }.to change { revision }.by(1)
      end

      travel 2.days do
        placement = watchlist.add!(episode)
        expect {
          watchlist.remove_media!(episode)
          watchlist.remove_media!(show)
        }.not_to change { revision }
        expect(contribution(:watchlist)).to have_attributes(active: true, activity_at: placement.created_at)

        history.add!(episode, consumed_at: Time.current)
        expect(watchlist.stack_items).to be_empty
        expect(contribution(:watchlist)).to have_attributes(active: true, activity_at: placement.created_at)

        replacement = watchlist.add!(episode)
        expect(contribution(:watchlist)).to have_attributes(active: true, activity_at: replacement.created_at)
        watchlist.remove_media!(episode)
        expect(contribution(:watchlist)).not_to be_active
      end
    end

    it "deduplicates standard stack entries and updates each affected show on stack deletion" do
      stack = FactoryBot.create(:stack, user:, private: true)
      other_stack = FactoryBot.create(:stack, user:)
      original = stack.add!(show)
      stack.add!(episode)
      other_stack.add!(season)

      expect { stack.destroy! }.not_to change { revision }
      expect(contribution(:stack)).to have_attributes(active: true, activity_at: original.created_at)
      expect { other_stack.destroy! }.to change { revision }.by(1)
      expect(contribution(:stack)).not_to be_active
    end
  end
end
