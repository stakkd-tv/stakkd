require "rails_helper"

RSpec.describe Popularities::PublishScore do
  describe "#call" do
    let(:person) { FactoryBot.create(:person) }
    let(:at) { Time.utc(2026, 12, 4, 12) }
    let(:popularity) { Popularity.find_by!(item: person) }

    def publisher(&calculation)
      Class.new(described_class) do
        define_method(:calculate_score, &calculation)
      end.new(person)
    end

    it "leaves a request made during calculation pending" do
      row = popularity
      row.request_recalculation!
      service = publisher do |at:|
        row.request_recalculation!
        {score: 5, calculated_at: at}
      end

      expect(service.call(at:)).to have_attributes(
        score: 5, requested_revision: 2, processed_revision: 1
      )
    end

    it "rejects an older calculation even when both publishers read the same revision" do
      popularity.request_recalculation!
      newer = publisher { |at:| {score: 7, calculated_at: at} }
      older = publisher do |at:|
        newer.call(at: at + 1.second)
        {score: 5, calculated_at: at}
      end

      expect(older.call(at:)).to be_nil
      expect(popularity.reload).to have_attributes(score: 7, processed_revision: 1)
    end
  end
end
