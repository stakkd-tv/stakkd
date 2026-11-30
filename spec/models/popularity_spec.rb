require "rails_helper"

RSpec.describe Popularity, type: :model do
  describe "associations" do
    it { should belong_to(:item) }
  end

  describe "validations" do
    subject { described_class.create!(item: FactoryBot.create(:movie)) }

    it { should allow_values("Movie", "Show", "Person").for(:item_type) }
    it { should_not allow_values("Season", "Episode", "User").for(:item_type) }
    it { should validate_uniqueness_of(:item_id).scoped_to(:item_type) }
  end
end
