require "rails_helper"
require_relative "shared_examples/image_galleries"

RSpec.describe "Company Galleries", type: :request do
  describe "GET /companies/:id/galleries/logos" do
    it_behaves_like "a ranked image gallery", :company, :logos do
      let(:gallery_path) { logos_company_galleries_path(record) }
    end
  end
end
