require "rails_helper"

RSpec.describe ReactionsController, type: :routing do
  describe "routing" do
    it "routes a comment reaction read to #show" do
      expect(get: "/reactions/comments/1").to route_to("reactions#show", target_type: "comments", target_id: "1")
    end

    it "routes an image reaction read to #show" do
      expect(get: "/reactions/images/1").to route_to("reactions#show", target_type: "images", target_id: "1")
    end

    it "routes setting a comment reaction to #update" do
      expect(put: "/reactions/comments/1").to route_to("reactions#update", target_type: "comments", target_id: "1")
    end

    it "routes setting an image reaction to #update" do
      expect(put: "/reactions/images/1").to route_to("reactions#update", target_type: "images", target_id: "1")
    end

    it "routes clearing a comment reaction to #destroy" do
      expect(delete: "/reactions/comments/1").to route_to("reactions#destroy", target_type: "comments", target_id: "1")
    end

    it "routes clearing an image reaction to #destroy" do
      expect(delete: "/reactions/images/1").to route_to("reactions#destroy", target_type: "images", target_id: "1")
    end

    it "rejects unsupported target types and invalid IDs" do
      expect(get: "/reactions/users/1").not_to be_routable
      expect(put: "/reactions/comments/1x").not_to be_routable
      expect(delete: "/reactions/images/0").not_to be_routable
    end
  end
end
