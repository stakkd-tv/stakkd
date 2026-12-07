require "rails_helper"

RSpec.describe MoviesController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/movies").to route_to("movies#index")
    end

    it "routes to #new" do
      expect(get: "/movies/new").to route_to("movies#new")
    end

    it "routes to #show" do
      expect(get: "/movies/1").to route_to("movies#show", id: "1")
    end

    it "routes to #edit" do
      expect(get: "/movies/1/edit").to route_to("movies#edit", id: "1")
    end

    it "routes to #create" do
      expect(post: "/movies").to route_to("movies#create")
    end

    it "routes to #update via PUT" do
      expect(put: "/movies/1").to route_to("movies#update", id: "1")
    end

    it "routes to #update via PATCH" do
      expect(patch: "/movies/1").to route_to("movies#update", id: "1")
    end

    it "routes to #posters" do
      expect(get: "/movies/1/posters").to route_to("movies#posters", id: "1")
    end

    it "routes to #backgrounds" do
      expect(get: "/movies/1/backgrounds").to route_to("movies#backgrounds", id: "1")
    end

    it "routes to #logos" do
      expect(get: "/movies/1/logos").to route_to("movies#logos", id: "1")
    end

    it "routes to #cast" do
      expect(get: "/movies/1/cast").to route_to("movies#cast", id: "1")
    end

    it "routes to #poster" do
      expect(get: "/movies/1/poster").to route_to("movies#poster", id: "1")
    end

    it "routes to #add_to_history" do
      expect(post: "/movies/1/add_to_history").to route_to("movies#add_to_history", id: "1")
    end

    it "routes to #add_to_stack" do
      expect(post: "/movies/1/add_to_stack").to route_to("movies#add_to_stack", id: "1")
    end

    it "routes to #create_and_add_to_stack" do
      expect(post: "/movies/1/create_and_add_to_stack").to route_to("movies#create_and_add_to_stack", id: "1")
    end

    it "routes to #remove_from_history" do
      expect(delete: "/movies/1/remove_from_history").to route_to("movies#remove_from_history", id: "1")
    end

    it "routes to #remove_from_stack" do
      expect(delete: "/movies/1/remove_from_stack").to route_to("movies#remove_from_stack", id: "1")
    end

    it "routes to #load_more_top_stacks" do
      expect(get: "/movies/1/load-more-top-stacks").to route_to("movies#load_more_top_stacks", id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(post: "/movies/1/add_to_watchlist").to route_to("movies#add_to_watchlist", id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(delete: "/movies/1/remove_from_watchlist").to route_to("movies#remove_from_watchlist", id: "1")
    end

    it "routes to #collection" do
      expect(get: "/movies/1/collection").to route_to("movies#collection", id: "1")
    end

    it "routes to #add_to_collection" do
      expect(post: "/movies/1/add_to_collection").to route_to("movies#add_to_collection", id: "1")
    end

    it "routes to #remove_collection_formats" do
      expect(delete: "/movies/1/remove_collection_formats").to route_to("movies#remove_collection_formats", id: "1")
    end

    it "routes to #remove_from_collection" do
      expect(delete: "/movies/1/remove_from_collection").to route_to("movies#remove_from_collection", id: "1")
    end

    it "routes to #set_rating" do
      expect(put: "/movies/1/rating").to route_to("movies#set_rating", id: "1")
    end

    it "routes to #remove_rating" do
      expect(delete: "/movies/1/rating").to route_to("movies#remove_rating", id: "1")
    end

    it "routes to #changes" do
      expect(get: "/movies/example-movie/changes").to route_to("movies#changes", id: "example-movie")
    end

    it "routes to #load_more_changes" do
      expect(get: "/movies/example-movie/load-more-changes").to route_to("movies#load_more_changes", id: "example-movie")
    end
  end
end
