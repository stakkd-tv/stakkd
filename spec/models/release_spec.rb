require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"

RSpec.describe Release, type: :model do
  describe "associations" do
    it { should belong_to(:movie) }
    it { should belong_to(:certification) }
    it { should have_one(:country).through(:certification) }
  end

  describe "validations" do
    it { should validate_presence_of(:type) }
    it { should validate_presence_of(:date) }
    it { should validate_inclusion_of(:type).in_array(Release::TYPES) }
  end

  describe "after_save :trigger_movie_update" do
    context "when the release is considered the main release for the movie" do
      it "should update the movie's release_date" do
        uk = FactoryBot.create(:country, code: "UK")
        cert_uk = FactoryBot.create(:certification, country: uk)
        movie = FactoryBot.create(:movie, country: uk)
        release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
      end
    end

    context "when the release is not considered the main release for the movie" do
      it "does not update the movies release date" do
        uk = FactoryBot.create(:country, code: "UK")
        cert_uk = FactoryBot.create(:certification, country: uk)
        movie = FactoryBot.create(:movie, country: uk)
        FactoryBot.create(:release, movie:, type: Release::PHYSICAL, certification: cert_uk, date: Date.yesterday)
        expect(movie.reload.release_date).to be_nil
        release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
        FactoryBot.create(:release, movie:, type: Release::TV, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
      end
    end
  end

  describe "after_destroy :trigger_movie_update" do
    context "when the release is considered the main release for the movie" do
      it "should update the movie's release_date" do
        uk = FactoryBot.create(:country, code: "UK")
        cert_uk = FactoryBot.create(:certification, country: uk)
        movie = FactoryBot.create(:movie, country: uk)
        release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
        release.destroy
        expect(movie.reload.release_date).to be_nil
      end
    end

    context "when the release is not considered the main release for the movie" do
      it "does not update the movies release date" do
        uk = FactoryBot.create(:country, code: "UK")
        cert_uk = FactoryBot.create(:certification, country: uk)
        movie = FactoryBot.create(:movie, country: uk)
        FactoryBot.create(:release, movie:, type: Release::PHYSICAL, certification: cert_uk, date: Date.yesterday)
        expect(movie.reload.release_date).to be_nil
        release = FactoryBot.create(:release, movie:, type: Release::THEATRICAL, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
        release2 = FactoryBot.create(:release, movie:, type: Release::TV, certification: cert_uk, date: Date.today)
        expect(movie.reload.release_date).to eq release.date
        release2.destroy
        expect(movie.reload.release_date).to eq release.date
      end
    end
  end

  describe ".inheritance_column" do
    it "should be empty" do
      expect(Release.inheritance_column).to be_nil
    end
  end

  it_behaves_like "tracked catalog content", :release, :movie, :certification_id
end
