require "rails_helper"

RSpec.describe Popularities::TitleScore do
  let(:now) { Time.utc(2026, 11, 29, 12) }
  let(:movie) { source("Movie", 1) }
  let(:show) { source("Show", 1) }

  def source(type, id, show_id: nil)
    Popularities::Source.new(item_type: type, item_id: id, show_id:)
  end

  def activity(user: 1, signal: :viewing, time: now, active: true, record: movie)
    Popularities::Activity.new(source: record, user_id: user, signal:, activity_at: time, active:)
  end

  def calculate(activities, title: movie, at: now)
    described_class.new(title:, activities:, at:).calculate
  end

  describe "#initialize" do
    it "rejects a season as the target rather than giving it its own score" do
      expect { described_class.new(title: source("Season", 1, show_id: 1), activities: [], at: now) }
        .to raise_error(ArgumentError, /movie or show/)
    end
  end

  describe "#calculate" do
    it "returns a complete zero score for an item with no activity" do
      expect(calculate([])).to eq(
        score: 0, viewing_score: 0, rating_score: 0, watchlist_score: 0,
        collection_score: 0, stack_score: 0, calculated_at: now, calculation_version: 1
      )
    end

    it "reproduces the plan's 54-point example" do
      evidence = (1..10).map { |user| activity(user:) }
      evidence += (11..14).map { |user| activity(user:, time: now - 14 * 86_400) }
      evidence += (1..5).map { |user| activity(user:, signal: :rating) }
      evidence += (20..27).map { |user| activity(user:, signal: :watchlist) }

      expect(calculate(evidence)).to include(score: 54, viewing_score: 36, rating_score: 10, watchlist_score: 8)
    end

    it "allows every signal to contribute once for the same user" do
      evidence = %i[viewing rating watchlist collection stack].map { |signal| activity(signal:) }
      expect(calculate(evidence)[:score]).to eq(8)
    end

    it "renews a viewer's contribution on rewatch rather than stacking it" do
      old_watch = activity(time: now - 14 * 86_400)
      expect(calculate([old_watch])[:score]).to eq(1.5)
      expect(calculate([old_watch, activity])[:score]).to eq(3)
      expect(calculate([activity, activity, old_watch])[:score]).to eq(3)
    end

    it "restores the previous watch when the latest watch is deleted" do
      evidence = [activity(time: now - 14 * 86_400), activity(active: false)]
      expect(calculate(evidence)[:score]).to eq(1.5)
      expect(calculate([activity(active: false)])[:score]).to eq(0)
    end

    it "ignores unknown and future watches without masking a valid watch" do
      evidence = [activity(time: nil), activity(time: now + 86_400), activity(time: now - 14 * 86_400)]
      expect(calculate(evidence)[:score]).to eq(1.5)
    end

    it "does not restore a deleted watch from undated active evidence" do
      evidence = [activity(time: now - 14 * 86_400, active: false), activity(time: nil)]
      expect(calculate(evidence)[:score]).to eq(0)
    end

    it "treats old and new releases equally because release date is not an input" do
      other_movie = source("Movie", 2)
      expect(calculate([activity])[:score]).to eq(
        calculate([activity(record: other_movie)], title: other_movie)[:score]
      )
    end

    it "does not confuse different movies or movies and shows with the same ID" do
      evidence = [activity, activity(record: source("Movie", 2)), activity(signal: :rating, record: show)]
      expect(calculate(evidence)[:score]).to eq(3)
    end

    it "can score an anticipated item from watchlisting alone" do
      evidence = (1..200).map { |user| activity(user:, signal: :watchlist) }
      expect(calculate(evidence)[:score]).to eq(200)
    end

    it "ends a watchlist contribution on manual removal" do
      expect(calculate([activity(signal: :watchlist, active: false)])[:score]).to eq(0)
    end

    it "replaces removed watchlist points with viewing points after watching" do
      evidence = [activity(signal: :watchlist, active: false), activity]
      expect(calculate(evidence)).to include(score: 3, watchlist_score: 0, viewing_score: 3)
    end

    %i[rating watchlist collection stack].each do |signal|
      it "does not refresh #{signal} interest on edits, duplicates, or re-addition" do
        original = activity(signal:, time: now - 14 * 86_400, active: false)
        readded = activity(signal:)
        expected = Popularities::Rules::WEIGHTS.fetch(signal) / 2.0

        expect(calculate([readded, original, readded])[:score]).to eq(expected)
        expect(calculate([original])[:score]).to eq(0)
      end

      it "uses the retained #{signal} timestamp when a mapped active entry is undated" do
        original = activity(signal:, record: show, time: now - 14 * 86_400, active: false)
        remaining = activity(signal:, record: source("Episode", 100, show_id: 1), time: nil)
        expected = Popularities::Rules::WEIGHTS.fetch(signal) / 2.0

        expect(calculate([original, remaining], title: show)[:score]).to eq(expected)
        expect(calculate([remaining], title: show)[:score]).to eq(0)
      end

      it "does not reactivate #{signal} interest from a future-dated entry" do
        original = activity(signal:, time: now - 14 * 86_400, active: false)
        future = activity(signal:, time: now + 86_400)
        current = activity(signal:)
        expected = Popularities::Rules::WEIGHTS.fetch(signal) / 2.0

        expect(calculate([original, future])[:score]).to eq(0)
        expect(calculate([future])[:score]).to eq(0)
        expect(calculate([original, future, current])[:score]).to eq(expected)
      end
    end

    it "does not refresh expired non-viewing interest by re-adding it" do
      evidence = [
        activity(signal: :watchlist, time: now - 180 * 86_400, active: false),
        activity(signal: :watchlist)
      ]
      expect(calculate(evidence)[:score]).to eq(0)
    end

    it "decays without any new activity and eventually reaches exactly zero" do
      expect(calculate([activity], at: now + 14 * 86_400)[:score]).to eq(1.5)
      expect(calculate([activity], at: now + 180 * 86_400)[:score]).to eq(0)
    end

    it "rounds the final score to six decimal places" do
      expect(calculate([activity(time: now - 7 * 86_400)])[:score]).to eq(BigDecimal("2.121320"))
    end

    it "preserves small contributions by rounding after summing, not before" do
      evidence = (1..100).map { |user| activity(user:, signal: :watchlist, time: now - 179 * 86_400) }
      # Rounding each contribution first would incorrectly give 0.014200.
      expect(calculate(evidence)[:score]).to eq(BigDecimal("0.014162"))
    end

    context "for shows" do
      it "counts one viewing contribution for a hundred episodes watched by one user" do
        episodes = (1..100).map { |id| activity(record: source("Episode", id, show_id: 1)) }
        expect(calculate(episodes, title: show)[:score]).to eq(3)
      end

      it "counts distinct viewers and uses their latest episode watch across seasons" do
        evidence = [
          activity(record: source("Episode", 1, show_id: 1), time: now - 14 * 86_400),
          activity(record: source("Episode", 2, show_id: 1)),
          activity(user: 2, record: source("Episode", 3, show_id: 1)),
          activity(record: source("Episode", 4, show_id: 2))
        ]
        expect(calculate(evidence, title: show)[:score]).to eq(6)
      end

      it "does not boost a show when old watches are entered today" do
        old_watch = activity(record: source("Episode", 1, show_id: 1), time: Time.utc(2010, 1, 1))
        expect(calculate([old_watch], title: show)[:score]).to eq(0)
      end

      it "deduplicates ratings at show, season, and episode level" do
        evidence = [show, source("Season", 10, show_id: 1), source("Episode", 100, show_id: 1)].map do |record|
          activity(signal: :rating, record:)
        end
        expect(calculate(evidence, title: show)[:score]).to eq(2)
      end

      it "counts episode ownership once per viewer regardless of repeated evidence or formats" do
        evidence = (1..100).flat_map do |id|
          entry = activity(signal: :collection, record: source("Episode", id, show_id: 1))
          [entry, entry]
        end
        expect(calculate(evidence, title: show)[:score]).to eq(1)
      end

      it "keeps one watchlist contribution while any mapped entry remains" do
        evidence = [
          activity(signal: :watchlist, record: show, active: false),
          activity(signal: :watchlist, record: source("Season", 10, show_id: 1))
        ]
        expect(calculate(evidence, title: show)[:score]).to eq(1)
      end
    end
  end
end
