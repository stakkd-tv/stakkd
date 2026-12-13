require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "Season Galleries", type: :request do
  describe "GET /shows/:show_id/seasons/:id/galleries/posters" do
    it_behaves_like "a ranked image gallery", :season, :posters do
      let(:gallery_path) { posters_show_season_galleries_path(record, show_id: record.show) }
    end
  end

  describe "GET /shows/:show_id/seasons/:id/galleries/videos" do
    it "returns http success and renders the videos" do
      season = FactoryBot.create(:season, videos: [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }])
      get videos_show_season_galleries_path(season, show_id: season.show)
      expect(response).to have_http_status(:success)
      assert_select "img[src*='example.png']"
    end
  end
end
