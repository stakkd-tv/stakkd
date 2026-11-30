RSpec.shared_examples "a model with popularity" do
  let(:factory) { described_class.model_name.singular }
  let(:item) { FactoryBot.create(factory) }

  describe "#popularity" do
    subject { item }

    it { should have_one(:popularity) }
  end

  describe ".with_popularity" do
    it "reads stored and missing scores in one query" do
      scored = item
      unscored = FactoryBot.create(factory)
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
    it "sorts both directions with ID as the tie-breaker" do
      first = item
      second = FactoryBot.create(factory)
      unscored = FactoryBot.create(factory)
      [first, second].each { |record| FactoryBot.create(:popularity, item: record, score: 12) }

      expect(described_class.ordered_by_popularity.map(&:id)).to eq([first.id, second.id, unscored.id])
      expect(described_class.with_popularity.ordered_by_popularity(:asc).map(&:id)).to eq([unscored.id, first.id, second.id])
    end
  end
end
