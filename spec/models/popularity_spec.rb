require "rails_helper"

RSpec.describe Popularity, type: :model do
  describe "associations" do
    it { should belong_to(:item) }
  end

  describe "validations" do
    subject { FactoryBot.create(:popularity) }

    context "when validating the polymorphic type" do
      # The matcher tries an unknown class name as well as supported types.
      before { allow(subject).to receive(:item).and_return(nil) }

      it { should validate_inclusion_of(:item_type).in_array(Popularity::ITEM_TYPES) }
    end

    it { should validate_uniqueness_of(:item_id).scoped_to(:item_type) }
  end

  describe ".pending" do
    it "returns only rows with outstanding work and can be scoped by item type" do
      clean = FactoryBot.create(:popularity)
      pending = FactoryBot.create(:popularity, requested_revision: 1)
      FactoryBot.create(:popularity, item: FactoryBot.create(:show), requested_revision: 1)

      expect(clean).to have_attributes(requested_revision: 0, processed_revision: 0)
      expect(described_class.pending.where(item_type: "Movie")).to contain_exactly(pending)
    end
  end

  describe ".request_recalculation_for_contributions" do
    it "increments each matched title once and leaves other titles alone" do
      owner = FactoryBot.create(:user)
      matched = FactoryBot.create(:popularity)
      unaffected = FactoryBot.create(:popularity)
      FactoryBot.create(:popularity_contribution, user: owner, item: matched.item)
      FactoryBot.create(:popularity_contribution, user: owner, item: matched.item, signal: "rating")
      FactoryBot.create(:popularity_contribution, item: unaffected.item)

      described_class.request_recalculation_for_contributions(PopularityContribution.where(user: owner))

      expect(matched.reload.requested_revision).to eq(1)
      expect(unaffected.reload.requested_revision).to eq(0)
    end
  end

  describe ".request_recalculation_for_people" do
    it "marks only the selected people pending" do
      selected = FactoryBot.create(:popularity, item: FactoryBot.create(:person))
      other = FactoryBot.create(:popularity, item: FactoryBot.create(:person))
      people = Person.where(id: selected.item_id).select(:id)

      expect { described_class.request_recalculation_for_people(people) }
        .to change { selected.reload.requested_revision }.by(1)
      expect(other.reload.requested_revision).to eq(0)
    end
  end

  describe ".lock_titles" do
    it "locks title rows in type and ID order using row locks" do
      movie = FactoryBot.create(:popularity)
      show = FactoryBot.create(:popularity, item: FactoryBot.create(:show))
      queries = []
      track_locks = ->(_name, _start, _finish, _id, payload) {
        queries << payload if payload[:sql].include?("FOR UPDATE")
      }

      described_class.transaction do
        ActiveSupport::Notifications.subscribed(track_locks, "sql.active_record") do
          described_class.lock_titles([["Show", show.item_id], ["Movie", movie.item_id]])
        end
      end

      expect(queries.map { |query| query[:binds].map(&:value_for_database) })
        .to eq([["Movie", movie.item_id], ["Show", show.item_id]])
      expect(queries.map { |query| query[:sql] }).to all(include('ORDER BY "popularities"."item_id" ASC FOR UPDATE'))
    end
  end

  describe "#request_recalculation!" do
    it "increments the stored revision for each request even from stale instances" do
      popularity = FactoryBot.create(:popularity)
      stale_copy = described_class.find(popularity.id)

      expect(popularity.request_recalculation!).to be(true)
      expect(stale_copy.request_recalculation!).to be(true)
      expect(popularity.reload.requested_revision).to eq(2)
      expect(described_class.pending).to contain_exactly(popularity)
    end
  end

  describe "#acknowledge_revision!" do
    let(:popularity) { FactoryBot.create(:popularity, requested_revision: 5) }

    it "leaves newer requests pending when an earlier revision finishes" do
      revision = popularity.requested_revision
      described_class.find(popularity.id).request_recalculation!

      expect(popularity.acknowledge_revision!(revision)).to be(true)
      expect(popularity.reload).to have_attributes(requested_revision: 6, processed_revision: 5)
      expect(described_class.pending).to contain_exactly(popularity)
      expect(popularity.acknowledge_revision!(6)).to be(true)
      expect(described_class.pending).to be_empty
    end

    it "ignores duplicate, older, and unrequested revisions" do
      expect(popularity.acknowledge_revision!(5)).to be(true)
      [5, 4, 6].each { |revision| expect(popularity.acknowledge_revision!(revision)).to be(false) }
      expect(popularity.reload.processed_revision).to eq(5)
    end
  end
end
