require "rails_helper"

RSpec.describe PeopleController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/people").to route_to("people#index")
    end

    it "routes to #new" do
      expect(get: "/people/new").to route_to("people#new")
    end

    it "routes to #show" do
      expect(get: "/people/1").to route_to("people#show", id: "1")
    end

    it "routes to #edit" do
      expect(get: "/people/1/edit").to route_to("people#edit", id: "1")
    end

    it "routes to #create" do
      expect(post: "/people").to route_to("people#create")
    end

    it "routes to #update via PUT" do
      expect(put: "/people/1").to route_to("people#update", id: "1")
    end

    it "routes to #update via PATCH" do
      expect(patch: "/people/1").to route_to("people#update", id: "1")
    end

    it "routes to #images via GET" do
      expect(get: "/people/1/images").to route_to("people#images", id: "1")
    end

    it "routes to #changes" do
      expect(get: "/people/example-person/changes").to route_to("people#changes", id: "example-person")
    end

    it "routes to #load_more_changes" do
      expect(get: "/people/example-person/load-more-changes").to route_to("people#load_more_changes", id: "example-person")
    end
  end
end
