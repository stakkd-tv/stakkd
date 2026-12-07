require "rails_helper"

RSpec.describe "catalog_changes/show.html.erb", type: :view do
  before do
    assign(:record, Movie.new(translated_title: "Alien"))
  end

  it "includes the record name in the page title" do
    assign(:entries, [])

    render

    expect(view.content_for(:title)).to eq("Stakkd - Alien changes")
  end

  it "renders each change summary in the order supplied" do
    assign(:entries, [
      double(summary: "Updated movie"),
      double(summary: "Created movie")
    ])

    render

    expect(Nokogiri::HTML.fragment(rendered).css("main li").map(&:text)).to eq(["Updated movie", "Created movie"])
  end

  it "explains when no changes are recorded" do
    assign(:entries, [])

    render

    assert_select "main p", text: "No changes recorded yet."
  end
end
