require "rails_helper"

RSpec.describe PopularityContribution, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    it { should belong_to(:item) }
  end

  describe "validations" do
    subject { FactoryBot.create(:popularity_contribution) }

    it { should allow_values("Movie", "Show").for(:item_type) }
    it { should_not allow_values("Season", "Episode", "Person").for(:item_type) }
    it { should allow_values(*PopularityContribution::SIGNALS).for(:signal) }
    it { should_not allow_value("like").for(:signal) }
    it { should validate_presence_of(:activity_at) }
    it { should validate_uniqueness_of(:item_id).scoped_to([:user_id, :item_type, :signal]) }
  end
end
