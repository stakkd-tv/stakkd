require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"

RSpec.describe ContentRating, type: :model do
  describe "associations" do
    it { should belong_to(:show) }
    it { should belong_to(:certification) }
  end

  describe "validations" do
    subject { FactoryBot.create(:content_rating) }

    it { should validate_uniqueness_of(:show_id).scoped_to(:certification_id) }
  end

  it_behaves_like "tracked catalog content", :content_rating, :show, :certification_id
end
