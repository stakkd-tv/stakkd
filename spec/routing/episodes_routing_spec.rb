require "rails_helper"

RSpec.describe EpisodesController, type: :routing do
  describe "routing" do
    it "routes to #new" do
      expect(get: "/shows/1/seasons/1/episodes/new").to route_to("episodes#new", season_id: "1", show_id: "1")
    end

    it "routes to #show" do
      expect(get: "/shows/1/seasons/1/episodes/1").to route_to("episodes#show", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #edit" do
      expect(get: "/shows/1/seasons/1/episodes/1/edit").to route_to("episodes#edit", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #create" do
      expect(post: "/shows/1/seasons/1/episodes").to route_to("episodes#create", season_id: "1", show_id: "1")
    end

    it "routes to #update via PUT" do
      expect(put: "/shows/1/seasons/1/episodes/1").to route_to("episodes#update", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #update via PATCH" do
      expect(patch: "/shows/1/seasons/1/episodes/1").to route_to("episodes#update", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #backgrounds" do
      expect(get: "/shows/1/seasons/1/episodes/1/backgrounds").to route_to("episodes#backgrounds", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #cast" do
      expect(get: "/shows/1/seasons/1/episodes/1/cast").to route_to("episodes#cast", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #add_to_history" do
      expect(post: "/shows/1/seasons/1/episodes/1/add_to_history").to route_to("episodes#add_to_history", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #add_to_stack" do
      expect(post: "/shows/1/seasons/1/episodes/1/add_to_stack").to route_to("episodes#add_to_stack", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #create_and_add_to_stack" do
      expect(post: "/shows/1/seasons/1/episodes/1/create_and_add_to_stack").to route_to("episodes#create_and_add_to_stack", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #remove_from_history" do
      expect(delete: "/shows/1/seasons/1/episodes/1/remove_from_history").to route_to("episodes#remove_from_history", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #remove_from_stack" do
      expect(delete: "/shows/1/seasons/1/episodes/1/remove_from_stack").to route_to("episodes#remove_from_stack", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #load_more_top_stacks" do
      expect(get: "/shows/1/seasons/1/episodes/1/load-more-top-stacks").to route_to("episodes#load_more_top_stacks", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(post: "/shows/1/seasons/1/episodes/1/add_to_watchlist").to route_to("episodes#add_to_watchlist", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #add_to_watchlist" do
      expect(delete: "/shows/1/seasons/1/episodes/1/remove_from_watchlist").to route_to("episodes#remove_from_watchlist", id: "1", season_id: "1", show_id: "1")
    end

    it "routes to #collection" do
      expect(get: "/shows/1/seasons/1/episodes/1/collection").to route_to("episodes#collection", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #add_to_collection" do
      expect(post: "/shows/1/seasons/1/episodes/1/add_to_collection").to route_to("episodes#add_to_collection", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #remove_collection_formats" do
      expect(delete: "/shows/1/seasons/1/episodes/1/remove_collection_formats").to route_to("episodes#remove_collection_formats", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #remove_from_collection" do
      expect(delete: "/shows/1/seasons/1/episodes/1/remove_from_collection").to route_to("episodes#remove_from_collection", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #set_rating" do
      expect(put: "/shows/1/seasons/1/episodes/1/rating").to route_to("episodes#set_rating", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #remove_rating" do
      expect(delete: "/shows/1/seasons/1/episodes/1/rating").to route_to("episodes#remove_rating", id: "1", show_id: "1", season_id: "1")
    end

    it "routes to #changes" do
      expect(get: "/shows/example-show/seasons/2/episodes/3/changes").to route_to("episodes#changes", id: "3", season_id: "2", show_id: "example-show")
    end

    it "routes to #load_more_changes" do
      expect(get: "/shows/example-show/seasons/2/episodes/3/load-more-changes").to route_to("episodes#load_more_changes", id: "3", season_id: "2", show_id: "example-show")
    end
  end
end
