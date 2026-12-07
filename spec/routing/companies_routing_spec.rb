require "rails_helper"

RSpec.describe CompaniesController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/companies").to route_to("companies#index")
    end

    it "routes to #new" do
      expect(get: "/companies/new").to route_to("companies#new")
    end

    it "routes to #show" do
      expect(get: "/companies/1").to route_to("companies#show", id: "1")
    end

    it "routes to #edit" do
      expect(get: "/companies/1/edit").to route_to("companies#edit", id: "1")
    end

    it "routes to #create" do
      expect(post: "/companies").to route_to("companies#create")
    end

    it "routes to #update via PUT" do
      expect(put: "/companies/1").to route_to("companies#update", id: "1")
    end

    it "routes to #update via PATCH" do
      expect(patch: "/companies/1").to route_to("companies#update", id: "1")
    end

    it "routes to #logos" do
      expect(get: "/companies/1/logos").to route_to("companies#logos", id: "1")
    end

    it "routes to #changes" do
      expect(get: "/companies/example-company/changes").to route_to("companies#changes", id: "example-company")
    end

    it "routes to #load_more_changes" do
      expect(get: "/companies/example-company/load-more-changes").to route_to("companies#load_more_changes", id: "example-company")
    end
  end
end
