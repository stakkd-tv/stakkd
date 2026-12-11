require "rails_helper"

RSpec.describe CommentsController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/comments").to route_to("comments#index")
    end

    it "routes to #replies" do
      expect(get: "/comments/1/replies").to route_to("comments#replies", id: "1")
    end

    it "routes both kinds of submission to #create" do
      expect(post: "/comments").to route_to("comments#create")
      expect(post: "/comments/1/replies").to route_to("comments#create", id: "1")
    end

    it "routes to #new" do
      expect(get: "/comments/new").to route_to("comments#new")
    end

    it "routes to #new_reply" do
      expect(get: "/comments/1/reply").to route_to("comments#new_reply", id: "1")
    end

    it "routes to #edit" do
      expect(get: "/comments/1/edit").to route_to("comments#edit", id: "1")
    end

    it "routes to #update" do
      expect(patch: "/comments/1").to route_to("comments#update", id: "1")
    end

    it "routes to #destroy" do
      expect(delete: "/comments/1").to route_to("comments#destroy", id: "1")
    end
  end
end
