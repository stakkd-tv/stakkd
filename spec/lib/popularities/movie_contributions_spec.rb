require "rails_helper"

RSpec.describe Popularities::MovieContributions do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:user, private: true) }
  let(:movie) { FactoryBot.create(:movie, :with_release_date, date_for_release: Date.current - 30) }
  let(:history) { Manage::History.new(user) }
  let(:contributions) { PopularityContribution.where(user:, item: movie) }

  def contribution(signal)
    contributions.find_by!(signal:)
  end

  def requested_revision
    Popularity.find_by!(item: movie).requested_revision
  end

  describe "#sync!" do
    it "raises for an unknown signal" do
      contributions = described_class.new(user_id: user.id, movie_id: movie.id)

      expect { contributions.sync!(:favorite) }.to raise_error(ArgumentError, /Unknown popularity signal/)
    end

    it "keeps fulfilled watchlist interest alongside viewing and restores the previous watch on deletion" do
      freeze_time do
        previous_watch = Time.current - 2.days
        history.add!(movie, consumed_at: previous_watch)
        user.watchlist!.add!(movie)
        watchlist_time = contribution(:watchlist).activity_at

        expect { history.add!(movie, consumed_at: Time.current) }.to change { requested_revision }.by(1)
        expect(contribution(:watchlist)).to have_attributes(active: true, activity_at: watchlist_time)
        expect(user.watchlist!.stack_items.where(item: movie)).to be_empty
        expect(contribution(:viewing)).to have_attributes(active: true, activity_at: Time.current)

        latest = user.history_items.where(item: movie).recently_consumed.first
        history.remove_entry!(latest.id)
        expect(contribution(:viewing)).to have_attributes(active: true, activity_at: previous_watch)

        history.remove_all(movie)
        expect(contribution(:viewing)).to have_attributes(active: false)
      end
    end

    it "ignores undated, future, and duplicate watches" do
      freeze_time do
        expect {
          [nil, 1.day.from_now].each { |time| history.add!(movie, consumed_at: time) }
        }.not_to change { requested_revision }
        expect(contributions).to be_empty

        history.add!(movie, consumed_at: Time.current)
        expect { history.add!(movie, consumed_at: Time.current) }.not_to change { requested_revision }
      end
    end

    it "renews a fulfilled watchlist contribution when planning a rewatch" do
      watchlist = user.watchlist!
      watchlist.add!(movie)
      history.add!(movie, consumed_at: 1.day.ago)

      travel 1.day do
        entry = watchlist.add!(movie)

        expect(contributions.where(signal: "watchlist")).to contain_exactly(
          have_attributes(active: true, activity_at: entry.created_at)
        )
        expect(contribution(:viewing)).to be_active
      end
    end

    it "deactivates a manually removed watchlist entry and renews it on re-addition" do
      watchlist = user.watchlist!
      watchlist.add!(movie)

      travel 1.day do
        watchlist.remove_media!(movie)
        expect(contribution(:watchlist)).to have_attributes(active: false)
        entry = watchlist.add!(movie)
        expect(contribution(:watchlist)).to have_attributes(active: true, activity_at: entry.created_at)
      end
    end

    it "keeps the timestamp on rating edits and renews it on re-addition" do
      ratings = Manage::Ratings.new(user)
      ratings.set!(movie, score: 5)
      first_rating = contribution(:rating).activity_at

      travel 1.day do
        expect { ratings.set!(movie, score: 8) }.not_to change { requested_revision }
        expect(contribution(:rating).activity_at).to eq(first_rating)
        ratings.remove!(movie)
        expect(contribution(:rating)).to have_attributes(active: false)
        rating = ratings.set!(movie, score: 4)
        expect(contribution(:rating)).to have_attributes(active: true, activity_at: rating.created_at)
      end
    end

    it "keeps the timestamp on format changes and renews it on re-addition" do
      collection = Manage::Collection.new(user)
      collection.add!(movie)
      first_collection = contribution(:collection).activity_at

      travel 1.day do
        expect { collection.add!(movie, formats: ["Blu-ray"]) }.not_to change { requested_revision }
        expect(contribution(:collection).activity_at).to eq(first_collection)
        collection.remove_all!(movie)
        expect(contribution(:collection)).to have_attributes(active: false)
        entry = collection.add!(movie).first
        expect(contribution(:collection)).to have_attributes(active: true, activity_at: entry.created_at)
      end
    end

    it "counts private lists, excludes official lists, and preserves interest until the final placement is removed" do
      private_stack = FactoryBot.create(:stack, user:, private: true)
      second_stack = FactoryBot.create(:stack, user:)
      official_stack = FactoryBot.create(:stack, :official)

      official_stack.add!(movie)
      expect(contributions).to be_empty

      entry = private_stack.add!(movie)
      first_placement = contribution(:stack).activity_at
      travel 1.day do
        expect { second_stack.add!(movie) }.not_to change { requested_revision }
        private_stack.remove_stack_item(entry)
        expect(contribution(:stack)).to have_attributes(active: true, activity_at: first_placement)

        second_stack.destroy!
        expect(contribution(:stack)).to have_attributes(active: false)
        entry = private_stack.add!(movie)
        expect(contribution(:stack)).to have_attributes(active: true, activity_at: entry.created_at)
      end
    end

    it "rolls back watchlist activity, contribution, and pending revision together" do
      watchlist = user.watchlist!
      expect {
        Stack.transaction(requires_new: true) do
          watchlist.add!(movie)
          expect(contribution(:watchlist)).to have_attributes(active: true)
          raise ActiveRecord::Rollback
        end
      }.not_to change { requested_revision }

      expect(watchlist.stack_items.where(item: movie)).to be_empty
      expect(contributions).to be_empty
    end
  end
end
