require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "Franchises Galleries", type: :request do
  describe "GET /franchises/:id/galleries/posters" do
    it_behaves_like "a ranked image gallery", :franchise, :posters do
      let(:gallery_path) { posters_franchise_galleries_path(record) }
    end
  end

  describe "GET /franchises/:id/galleries/logos" do
    it_behaves_like "a ranked image gallery", :franchise, :logos do
      let(:gallery_path) { logos_franchise_galleries_path(record) }
    end
  end

  describe "GET /franchises/:id/galleries/backgrounds" do
    it_behaves_like "a ranked image gallery", :franchise, :backgrounds do
      let(:gallery_path) { backgrounds_franchise_galleries_path(record) }
    end
  end
end
