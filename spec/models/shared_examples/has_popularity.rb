RSpec.shared_examples "a model with popularity" do
  let(:factory) { described_class.model_name.singular }
  let(:item) { FactoryBot.create(factory) }

  describe "associations" do
    subject { item }

    it { should have_one(:popularity) }
    it { should have_many(:popularity_contributions).dependent(:delete_all) }
  end

  describe "after_create :create_initial_popularity" do
    it "creates a zero-score row with the item" do
      expect(Popularity.find_by!(item:).score).to eq(0)
    end

    it "rolls back the popularity row with the item" do
      record = FactoryBot.build(factory)
      item_id = nil
      described_class.transaction(requires_new: true) do
        record.save!
        item_id = record.id
        expect(Popularity.exists?(item: record)).to be(true)
        raise ActiveRecord::Rollback
      end

      expect(described_class.exists?(item_id)).to be(false)
      expect(Popularity.exists?(item_type: described_class.polymorphic_name, item_id:)).to be(false)
    end
  end

  describe "before_destroy :delete_popularity" do
    it "removes the popularity row and any title contributions" do
      if item.is_a?(Movie) || item.is_a?(Show)
        FactoryBot.create(:popularity_contribution, item:)
      end

      if item.is_a?(Show)
        # Season teardown loads its own dependent associations.
        ActiveRecord::Associations::Preloader.new(records: [item], associations: :seasons).call
        item.seasons.each { |season| season.strict_loading!(false) }
      end
      item.destroy!

      expect(Popularity.exists?(item:)).to be(false)
      expect(PopularityContribution.exists?(item:)).to be(false)
    end
  end

  describe ".with_popularity" do
    it "reads stored and missing scores in one query" do
      scored = item
      unscored = FactoryBot.create(factory)
      Popularity.find_by!(item: unscored).destroy!
      FactoryBot.create(:popularity, item: scored, score: 12.5)

      queries = []
      track_query = ->(_name, _start, _finish, _id, payload) {
        queries << payload[:sql] if payload[:sql].start_with?("SELECT")
      }
      scores = ActiveSupport::Notifications.subscribed(track_query, "sql.active_record") do
        described_class.with_popularity.to_h { |record| [record.id, record.popularity_score] }
      end

      expect(queries.size).to eq(1)
      expect(scores).to include(scored.id => 12.5, unscored.id => 0)
    end
  end

  describe ".ordered_by_popularity" do
    it "ranks stored scores with stable ties and includes zero-score rows across pages" do
      first = item
      second = FactoryBot.create(factory)
      zero = FactoryBot.create(factory)
      [first, second].each { |record| FactoryBot.create(:popularity, item: record, score: 12) }
      relation = described_class.where(id: [first.id, second.id, zero.id]).distinct.ordered_by_popularity
      page = relation.paginate(page: 2, per_page: 1)

      expect(page.map(&:id)).to eq([second.id])
      expect(page.total_entries).to eq(3)
      expect(relation.map { |record| [record.id, record.popularity_score] })
        .to eq([[first.id, 12], [second.id, 12], [zero.id, 0]])
    end

    it "sorts ascending with ID as the tie-breaker" do
      first = item
      second = FactoryBot.create(factory)
      zero = FactoryBot.create(factory)
      [first, second].each { |record| FactoryBot.create(:popularity, item: record, score: 12) }

      expect(described_class.with_popularity.ordered_by_popularity(:asc).map(&:id)).to eq([zero.id, first.id, second.id])
    end
  end
end
