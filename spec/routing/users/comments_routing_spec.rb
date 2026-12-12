require "rails_helper"

module Users
  RSpec.describe CommentsController, type: :routing do
    describe "routing" do
      it "routes to #index" do
        expect(get: "/users/1/comments").to route_to("users/comments#index", user_id: "1")
      end
    end
  end
end
