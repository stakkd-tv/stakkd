require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "People Galleries", type: :request do
  describe "GET /people/:id/galleries/images" do
    it_behaves_like "a ranked image gallery", :person, :images do
      let(:gallery_path) { images_person_galleries_path(record) }
    end
  end
end
