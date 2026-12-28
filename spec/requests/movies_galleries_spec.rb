require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "Movies Galleries", type: :request do
  describe "GET /movies/:id/galleries/posters" do
    it_behaves_like "a ranked image gallery", :movie, :posters do
      let(:gallery_path) { posters_movie_galleries_path(record) }
    end
  end

  describe "GET /movies/:id/galleries/logos" do
    it_behaves_like "a ranked image gallery", :movie, :logos do
      let(:gallery_path) { logos_movie_galleries_path(record) }
    end
  end

  describe "GET /movies/:id/galleries/backgrounds" do
    it_behaves_like "a ranked image gallery", :movie, :backgrounds do
      let(:gallery_path) { backgrounds_movie_galleries_path(record) }
    end
  end

  describe "GET /movies/:id/galleries/videos" do
    it "returns http success and renders the videos" do
      movie = FactoryBot.create(:movie, videos: [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }])
      get videos_movie_galleries_path(movie)
      expect(response).to have_http_status(:success)
      assert_select "img[src*='example.png']"
      assert_select "a i.ph-fill.ph-play"
    end
  end
end
