require "rails_helper"

RSpec.describe "admin/dashboard/index.html.erb", type: :view do
  it "sets the dashboard breadcrumb" do
    render
    expect(view.content_for(:breadcrumbs)).to include("Administration", "Dashboard")
  end
end
