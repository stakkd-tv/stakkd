require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "Show Galleries", type: :request do
  describe "GET /shows/:id/galleries/posters" do
    it_behaves_like "a ranked image gallery", :show, :posters do
      let(:gallery_path) { posters_show_galleries_path(record) }
    end
  end

  describe "GET /shows/:id/galleries/logos" do
    it_behaves_like "a ranked image gallery", :show, :logos do
      let(:gallery_path) { logos_show_galleries_path(record) }
    end
  end

  describe "GET /shows/:id/galleries/backgrounds" do
    it_behaves_like "a ranked image gallery", :show, :backgrounds do
      let(:gallery_path) { backgrounds_show_galleries_path(record) }
    end
  end

  describe "GET /shows/:id/galleries/videos" do
    it "returns http success and renders the videos" do
      show = FactoryBot.create(:show, videos: [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }])
      get videos_show_galleries_path(show)
      expect(response).to have_http_status(:success)
      assert_select "img[src*='example.png']"
    end
  end
end
