require "rails_helper"

RSpec.describe ShowsController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/shows").to route_to("shows#index")
    end

    it "routes to #new" do
      expect(get: "/shows/new").to route_to("shows#new")
    end

    it "routes to #show" do
      expect(get: "/shows/1").to route_to("shows#show", id: "1")
    end

    it "routes to #edit" do
      expect(get: "/shows/1/edit").to route_to("shows#edit", id: "1")
    end

    it "routes to #create" do
      expect(post: "/shows").to route_to("shows#create")
    end

    it "routes to #update via PUT" do
      expect(put: "/shows/1").to route_to("shows#update", id: "1")
    end

    it "routes to #update via PATCH" do
      expect(patch: "/shows/1").to route_to("shows#update", id: "1")
    end

    it "routes to #posters" do
      expect(get: "/shows/1/posters").to route_to("shows#posters", id: "1")
    end

    it "routes to #backgrounds" do
      expect(get: "/shows/1/backgrounds").to route_to("shows#backgrounds", id: "1")
    end

    it "routes to #logos" do
      expect(get: "/shows/1/logos").to route_to("shows#logos", id: "1")
    end

    it "routes to #cast" do
      expect(get: "/shows/1/cast").to route_to("shows#cast", id: "1")
    end

    it "routes to #poster" do
      expect(get: "/shows/1/poster").to route_to("shows#poster", id: "1")
    end

    it "routes to #add_to_history" do
      expect(post: "/shows/1/add_to_history").to route_to("shows#add_to_history", id: "1")
    end

    it "routes to #add_to_stack" do
      expect(post: "/shows/1/add_to_stack").to route_to("shows#add_to_stack", id: "1")
    end

    it "routes to #create_and_add_to_stack" do
      expect(post: "/shows/1/create_and_add_to_stack").to route_to("shows#create_and_add_to_stack", id: "1")
    end

    it "routes to #remove_from_history" do
      expect(delete: "/shows/1/remove_from_history").to route_to("shows#remove_from_history", id: "1")
    end

    it "routes to #remove_from_stack" do
      expect(delete: "/shows/1/remove_from_stack").to route_to("shows#remove_from_stack", id: "1")
    end

    it "routes to #load_more_top_stacks" do
      expect(get: "/shows/1/load-more-top-stacks").to route_to("shows#load_more_top_stacks", id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(post: "/shows/1/add_to_watchlist").to route_to("shows#add_to_watchlist", id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(delete: "/shows/1/remove_from_watchlist").to route_to("shows#remove_from_watchlist", id: "1")
    end

    it "routes to #collection" do
      expect(get: "/shows/1/collection").to route_to("shows#collection", id: "1")
    end

    it "routes to #add_to_collection" do
      expect(post: "/shows/1/add_to_collection").to route_to("shows#add_to_collection", id: "1")
    end

    it "routes to #remove_collection_formats" do
      expect(delete: "/shows/1/remove_collection_formats").to route_to("shows#remove_collection_formats", id: "1")
    end

    it "routes to #remove_from_collection" do
      expect(delete: "/shows/1/remove_from_collection").to route_to("shows#remove_from_collection", id: "1")
    end

    it "routes to #set_rating" do
      expect(put: "/shows/1/rating").to route_to("shows#set_rating", id: "1")
    end

    it "routes to #remove_rating" do
      expect(delete: "/shows/1/rating").to route_to("shows#remove_rating", id: "1")
    end

    it "routes to #changes" do
      expect(get: "/shows/example-show/changes").to route_to("shows#changes", id: "example-show")
    end

    it "routes to #load_more_changes" do
      expect(get: "/shows/example-show/load-more-changes").to route_to("shows#load_more_changes", id: "example-show")
    end
  end
end
