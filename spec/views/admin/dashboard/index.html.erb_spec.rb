require "rails_helper"

RSpec.describe "admin/dashboard/index.html.erb", type: :view do
  it "sets the page title" do
    render
    expect(view.content_for(:title)).to eq("Dashboard | Stakkd Administration")
  end
end
