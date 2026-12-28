require "rails_helper"

RSpec.describe "pages/about.html.erb", type: :view do
  it "shows the downward arrow on the features link" do
    assign(:contributors, [])
    render

    assert_select "a[href='#about-features'] i.ph-fill.ph-arrow-down[aria-hidden='true']"
  end

  it "renders the nine feature icons in order" do
    assign(:contributors, [])
    render

    icons = %w[check-square magnifying-glass film-strip list stack chart-bar chats puzzle-piece hard-drives]
    assert_select "section[aria-labelledby='about-features']" do
      icons.each_with_index do |icon, index|
        assert_select "li:nth-child(#{index + 1}) i.ph-fill.ph-#{icon}[aria-hidden='true']", count: 1
      end
    end
  end
end
