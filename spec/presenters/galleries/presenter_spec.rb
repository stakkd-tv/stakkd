require "rails_helper"

module Galleries
  RSpec.describe Presenter, type: :presenter do
    describe "#tabs" do
      it "returns the information for the records galleries" do
        movie = FactoryBot.create(
          :movie,
          posters: [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")],
          backgrounds: [
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
            Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")
          ],
          logos: [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")],
          videos: [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }]
        )
        presenter = Presenter.new(movie)
        expect(presenter.tabs).to match([
          {
            name: "Posters",
            images: [be_a(ActiveStorage::VariantWithRecord)],
            aspect: "min-w-40 max-w-40 aspect-2/3",
            view_more_path: "/movies/#{movie.slug}/galleries/posters",
            partial: "shared/gallery"
          },
          {
            name: "Backgrounds",
            images: [be_a(ActiveStorage::VariantWithRecord)] * 3,
            aspect: "min-w-[425px] max-w-[425px] aspect-video",
            view_more_path: "/movies/#{movie.slug}/galleries/backgrounds",
            partial: "shared/gallery"
          },
          {
            name: "Logos",
            images: [be_a(ActiveStorage::VariantWithRecord)],
            aspect: "min-w-60 max-w-60 aspect-square",
            view_more_path: "/movies/#{movie.slug}/galleries/logos",
            partial: "shared/gallery"
          },
          {
            name: "Videos",
            images: movie.videos.to_a,
            aspect: "min-w-[425px] max-w-[425px] aspect-video",
            view_more_path: "/movies/#{movie.slug}/galleries/videos",
            partial: "shared/video_gallery"
          }
        ])
      end

      it "uses the ranked order for the preview and the record's main image" do
        movie = FactoryBot.create(:movie, posters: [
          Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
          Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")
        ])
        first, winner = movie.posters.attachments.to_a
        winner.reactions.create!(user: FactoryBot.create(:user), kind: :like)

        posters = Presenter.new(movie).tabs.find { |tab| tab[:name] == "Posters" }
        expect(posters[:images].map(&:blob)).to eq([winner.blob, first.blob])
        expect(movie.poster).to eq(winner)
      end

      context "when the record is not a top level record e.g. a season" do
        it "correctly sets the view more path to include parent records" do
          season = FactoryBot.create(
            :season,
            number: 1,
            posters: [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")],
            videos: [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }]
          )
          presenter = Presenter.new(season)
          expect(presenter.tabs).to match([
            {
              name: "Posters",
              images: [be_a(ActiveStorage::VariantWithRecord)],
              aspect: "min-w-40 max-w-40 aspect-2/3",
              view_more_path: "/shows/#{season.show.slug}/seasons/1/galleries/posters",
              partial: "shared/gallery"
            },
            {
              name: "Videos",
              images: season.videos.to_a,
              aspect: "min-w-[425px] max-w-[425px] aspect-video",
              view_more_path: "/shows/#{season.show.slug}/seasons/1/galleries/videos",
              partial: "shared/video_gallery"
            }
          ])
        end
      end
    end
  end
end
