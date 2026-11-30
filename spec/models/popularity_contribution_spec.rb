require "rails_helper"

RSpec.describe PopularityContribution, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    it { should belong_to(:item) }
  end

  describe "validations" do
    subject { FactoryBot.create(:popularity_contribution) }

    context "when validating the polymorphic type" do
      # The matcher tries an unknown class name as well as supported types.
      before { allow(subject).to receive(:item).and_return(nil) }

      it { should validate_inclusion_of(:item_type).in_array(PopularityContribution::ITEM_TYPES) }
    end

    it { should validate_inclusion_of(:signal).in_array(PopularityContribution::SIGNALS) }
    it { should validate_presence_of(:activity_at) }
    it { should validate_uniqueness_of(:item_id).scoped_to([:user_id, :item_type, :signal]) }
  end
end
