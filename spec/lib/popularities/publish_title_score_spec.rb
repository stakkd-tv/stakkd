require "rails_helper"

RSpec.describe Popularities::PublishTitleScore do
  include ActiveSupport::Testing::TimeHelpers

  describe "#call" do
    let(:movie) { FactoryBot.create(:movie) }
    let(:popularity) { Popularity.find_by!(item: movie) }
    let(:at) { Time.utc(2026, 12, 4, 12) }
    let(:publisher) { described_class.new(movie) }

    def add_contribution(**attributes)
      FactoryBot.create(:popularity_contribution, item: movie, activity_at: at, **attributes)
    end

    context "with a show" do
      let(:show) { FactoryBot.create(:show) }

      it "publishes one viewing component for a bulk watch and preserves fulfilled watchlist interest" do
        season = FactoryBot.create(:season, show:)
        FactoryBot.create(:episode, season:, original_air_date: at.to_date - 2)
        FactoryBot.create(:episode, season:, number: 2, original_air_date: at.to_date - 1)
        user = FactoryBot.create(:user)
        FactoryBot.create(:popularity_contribution, item: movie, activity_at: at)

        travel_to(at) do
          user.watchlist!.add!(show)
          Manage::History.new(user).add!(show, consumed_at: Time.current)
          described_class.new(show).call
        end

        show_popularity = Popularity.find_by!(item: show)
        expect(user.history_items.count).to eq(2)
        expect(show_popularity).to have_attributes(
          score: 4, viewing_score: 3, watchlist_score: 1,
          calculated_at: at, next_refresh_at: at + 1.hour, processed_revision: 2
        )
        expect(Show.with_popularity.find(show.id).popularity_score).to eq(4)
        expect(popularity.reload.calculated_at).to be_nil
      end

      it "clears a show's score and refresh schedule when its activity expires" do
        FactoryBot.create(:popularity_contribution, item: show, activity_at: at)
        show_publisher = described_class.new(show)
        show_publisher.call(at:)

        expect(show_publisher.call(at: at + 180.days)).to have_attributes(
          score: 0, viewing_score: 0, next_refresh_at: nil
        )
      end
    end

    it "publishes the weighted score and components, acknowledges work, and schedules decay" do
      add_contribution
      add_contribution(signal: "watchlist", activity_at: at - 14.days)
      add_contribution(signal: "rating", active: false)
      add_contribution(signal: "stack", activity_at: at + 1.second)
      FactoryBot.create(:popularity_contribution, activity_at: at)
      popularity.request_recalculation!

      publisher.call(at:)

      expect(popularity.reload).to have_attributes(
        score: 3.5, viewing_score: 3, watchlist_score: 0.5, rating_score: 0,
        collection_score: 0, stack_score: 0,
        calculated_at: at, calculation_version: Popularities::Rules::CALCULATION_VERSION,
        processed_revision: 1, next_refresh_at: at + 1.hour
      )
      expect(Movie.with_popularity.find(movie.id).popularity_score).to eq(3.5)
    end

    it "refreshes decay without a pending revision and clears the schedule at zero" do
      add_contribution
      publisher.call(at:)

      publisher.call(at: at + 14.days)
      expect(popularity.reload).to have_attributes(score: 1.5, next_refresh_at: at + 14.days + 1.hour)

      publisher.call(at: at + 180.days)
      expect(popularity.reload).to have_attributes(score: 0, viewing_score: 0, next_refresh_at: nil)
    end

    it "publishes both viewing and fulfilled watchlist interest from real activity writes" do
      user = FactoryBot.create(:user)
      entry = user.watchlist!.add!(movie)
      watched_at = entry.created_at
      Manage::History.new(user).add!(movie, consumed_at: watched_at)

      publisher.call(at: watched_at)

      expect(StackItem.exists?(entry.id)).to be(false)
      expect(popularity.reload).to have_attributes(score: 4, viewing_score: 3, watchlist_score: 1)
      expect(Popularity.pending).not_to include(popularity)
    end

    it "leaves a newer request pending when it arrives during calculation" do
      add_contribution
      popularity.request_recalculation!
      allow(Popularities::TitleScore).to receive(:new).and_wrap_original do |build, **args|
        popularity.request_recalculation!
        build.call(**args)
      end

      publisher.call(at:)

      expect(popularity.reload).to have_attributes(requested_revision: 2, processed_revision: 1, score: 3)
      expect(Popularity.pending).to include(popularity)
    end

    it "does not overwrite a newer result published during calculation" do
      add_contribution
      popularity.request_recalculation!
      allow(Popularities::TitleScore).to receive(:new).and_wrap_original do |build, **args|
        calculator = build.call(**args)
        if args.fetch(:at) == at
          popularity.request_recalculation!
          described_class.new(movie).call(at: at + 14.days)
        end
        calculator
      end

      expect(publisher.call(at:)).to be_nil
      expect(popularity.reload).to have_attributes(processed_revision: 2, score: 1.5, calculated_at: at + 14.days)
    end

    it "skips an older refresh of the same revision and a duplicate calculation" do
      add_contribution
      newer_at = at + 14.days
      publisher.call(at: newer_at)

      expect(publisher.call(at:)).to be_nil
      expect(publisher.call(at: newer_at)).to be_nil
      expect(popularity.reload).to have_attributes(score: 1.5, calculated_at: newer_at)
    end

    it "rolls back both the score and acknowledgement with the publishing transaction" do
      add_contribution
      popularity.request_recalculation!

      Popularity.transaction(requires_new: true) do
        publisher.call(at:)
        expect(popularity.reload).to have_attributes(score: 3, processed_revision: 1)
        raise ActiveRecord::Rollback
      end

      expect(popularity.reload).to have_attributes(score: 0, processed_revision: 0, requested_revision: 1)
    end

    it "marks eligible people once when the total changes and skips an unchanged total" do
      person = FactoryBot.create(:person)
      FactoryBot.create(:cast_member, record: movie, person:)
      FactoryBot.create(:crew_member, record: movie, person:, job: FactoryBot.create(:job, name: "Director"))
      ineligible = FactoryBot.create(:crew_member, record: movie)
      affected = Popularity.find_by!(item: person)
      unaffected = Popularity.find_by!(item_id: ineligible.person_id, item_type: "Person")
      add_contribution

      expect { publisher.call(at:) }.to change { affected.reload.requested_revision }.by(1)
      expect(unaffected.reload.requested_revision).to eq(0)

      popularity.update!(viewing_score: 0)
      expect { publisher.call(at: at + Rational(1, 1_000_000)) }.not_to change { affected.reload.requested_revision }
      expect(popularity.reload.viewing_score).to eq(3)

      expect { publisher.call(at: at + 180.days) }.to change { affected.reload.requested_revision }.by(1)
    end

    it "rolls back the request for credited people when the title publish rolls back" do
      credit = FactoryBot.create(:cast_member, record: movie)
      affected = Popularity.find_by!(item_type: "Person", item_id: credit.person_id)
      add_contribution

      expect {
        Popularity.transaction(requires_new: true) do
          publisher.call(at:)
          raise ActiveRecord::Rollback
        end
      }.not_to change { affected.reload.requested_revision }
      expect(popularity.reload.score).to eq(0)
    end
  end
end
