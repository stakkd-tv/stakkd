require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"

RSpec.describe GenreAssignment, type: :model do
  describe "associations" do
    it { should belong_to(:genre) }
    it { should belong_to(:record) }
  end

  describe "validations" do
    subject { FactoryBot.create(:genre_assignment) }
    it { should validate_uniqueness_of(:genre_id).scoped_to([:record_type, :record_id]) }
  end

  it_behaves_like "tracked catalog content", :genre_assignment, :record, :genre_id
end
