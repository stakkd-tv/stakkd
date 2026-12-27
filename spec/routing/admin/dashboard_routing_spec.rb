require "rails_helper"

module Admin
  RSpec.describe DashboardController, type: :routing do
    describe "routing" do
      it "routes to #index" do
        expect(get: "/admin").to route_to("admin/dashboard#index")
      end
    end
  end
end
