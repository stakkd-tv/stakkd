require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"

RSpec.describe CompanyAssignment, type: :model do
  describe "associations" do
    it { should belong_to(:company) }
    it { should belong_to(:record) }
  end

  describe "validations" do
    subject { FactoryBot.create(:company_assignment) }
    it { should validate_uniqueness_of(:company_id).scoped_to([:record_type, :record_id]) }
  end

  it_behaves_like "tracked catalog content", :company_assignment, :record, :company_id
end
