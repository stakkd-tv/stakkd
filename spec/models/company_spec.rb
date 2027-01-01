require "rails_helper"
require_relative "shared_examples/commentable"
require_relative "shared_examples/reportable"
require_relative "shared_examples/has_tracked_changes"
require_relative "shared_examples/slugify"
require_relative "shared_examples/has_galleries"
require_relative "shared_examples/routable"

RSpec.describe Company, type: :model do
  describe "associations" do
    it { should belong_to(:country) }
    it { should have_many(:company_assignments).dependent(:destroy) }
  end

  describe "validations" do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:name_kebab) }
  end

  it_behaves_like "a model with galleries", :company, [:logos]

  describe "#to_s" do
    it "returns the company name" do
      company = Company.new(name: "Acme Corp")
      expect(company.to_s).to eq("Acme Corp")
    end
  end

  it_behaves_like "a routable model" do
    let(:record) { FactoryBot.create(:company) }
    let(:ordered_related_records) { [record] }
    let(:route_name) { "company" }
    let(:related_records) { {company: record} }
    let(:records_for_polymorphic_paths) { {id: record} }
    let(:records_for_polymorphic_paths_with_full_id) { {company_id: record} }
  end

  describe "#logo_url" do
    context "when there are no logos" do
      it "returns nil" do
        company = Company.new
        expect(company.logo_url).to be_nil
      end
    end

    context "when there are logos" do
      it "returns a logo URL" do
        company = FactoryBot.create(
          :company,
          logos: [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")]
        )
        expect(company.logo_url).to be_a(String)
      end
    end
  end

  it_behaves_like "a slugified model", :company, :name

  it_behaves_like "a model with tracked changes", :company, :description, "Updated company description" do
    it "keeps both country labels when the company changes country" do
      old_country = record.country
      new_country = FactoryBot.create(:country, translated_name: "France")

      record.update!(country: new_country)
      version = versions.find_by!(event: "update")

      expect(version.changeset.fetch("country_id")).to eq([old_country.id, new_country.id])
      expect(version.reference_labels.fetch("country_id")).to eq(
        old_country.id.to_s => old_country.translated_name,
        new_country.id.to_s => new_country.translated_name
      )
    end
  end

  it_behaves_like "a commentable model", :company

  it_behaves_like "a reportable model" do
    let(:reportable) { FactoryBot.create(:company) }
  end
end
