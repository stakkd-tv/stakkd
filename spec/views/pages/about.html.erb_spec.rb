require "rails_helper"

RSpec.describe "pages/about.html.erb", type: :view do
  it "shows the downward arrow on the features link" do
    assign(:contributors, [])
    render

    assert_select "a[href='#about-features'] i.ph-fill.ph-arrow-down[aria-hidden='true']"
  end
end
