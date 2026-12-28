require "rails_helper"

RSpec.describe "catalog_changes/show.html.erb", type: :view do
  let(:timestamp) { Time.utc(2026, 12, 7, 14, 42) }
  let(:movie) { Movie.new(translated_title: "Alien") }

  before do
    allow(movie).to receive(:poster).with(variant: :thumb).and_return("/alien-poster.jpg")
    allow(movie).to receive(:to_param).and_return("alien")
    allow(movie).to receive(:persisted?).and_return(true)
    assign(:record, movie)
    assign(:load_more_changes_path, load_more_changes_movie_path(movie, page: 2, format: :turbo_stream))
  end

  def assign_entries(entries, total_entries: entries.size)
    assign(:entries, WillPaginate::Collection.create(1, entries.size, total_entries) { |page| page.replace(entries) })
  end

  def entry(action, subject, contributor, changes = [])
    CatalogAudit::Entries::Entry.new(id: 1, timestamp:, action:, subject:, contributor:,
      summary: "#{action} #{subject}", changes:)
  end

  def change(label, before, after)
    CatalogAudit::FieldChanges::Change.new(field: label.underscore, label:, before:, after:)
  end

  it "uses the movie header with its thumbnail and link back to the record" do
    assign_entries([])

    render

    assert_select "img[src='/alien-poster.jpg']"
    assert_select "a[href='/movies/alien'] h3", text: "Alien"
  end

  it "includes the record name in the page title" do
    assign_entries([])

    render

    expect(view.content_for(:title)).to eq("Stakkd - Alien changes")
  end

  it "shows the matching icon for each change" do
    icons = {"Added" => "plus", "Updated" => "pencil-simple", "Removed" => "minus"}
    assign_entries(icons.keys.map { |action| entry(action, "alternative name", "System") })

    render

    icons.each do |action, icon|
      assert_select "details[aria-label=?] .disclosure-icon i.ph-fill.ph-#{icon}", "#{action} alternative name"
    end
  end

  it "renders the timeline in order with attribution and timestamps" do
    assign_entries([
      entry("Updated", "movie", "System"),
      entry("Created", "movie", "Deleted user")
    ], total_entries: 15)

    render

    document = Nokogiri::HTML.fragment(rendered)
    expect(document.css("summary .font-domine").map(&:text)).to eq(["Updated movie", "Created movie"])
    assert_select "main p", text: "15 recorded changes"
    assert_select "main i.ph-fill.ph-clock-counter-clockwise"
    assert_select "main p", text: "Newest first"
    assert_select "main p i.ph-fill.ph-sort-ascending"
    assert_select "turbo-frame#load_more_changes[loading='lazy'][src='/movies/alien/load-more-changes.turbo_stream?page=2']"
    assert_select "summary", text: /System/
    assert_select "summary", text: /Deleted user/
    assert_select "summary time[datetime='2026-12-07T14:42:00Z']", count: 2
  end

  it "renders long contributor text as text and distinguishes blanks from zero" do
    overview = "<script>alert(1)</script>\n#{"Long overview. " * 40}"
    assign_entries([entry("Updated", "movie", "CatalogEditor", [
      change("Overview", nil, overview),
      change("Runtime", 0, 117)
    ])])

    render

    assert_select "turbo-frame[id='load_more_changes']", count: 0
    assert_select "details script", count: 0
    expect(Nokogiri::HTML.fragment(rendered).css("dd p").map(&:text)).to include(overview)
    assert_select "dd p", text: "Not set"
    assert_select "dd p", text: "0"
  end

  it "shows only the relevant side for additions and removals" do
    assign_entries([
      entry("Added", "keyword", "System", [change("Keyword", nil, "space horror")]),
      entry("Removed", "cast member", "Deleted user", [change("Person", "John Hurt", nil)])
    ])

    render

    assert_select "li:first-child dd" do
      assert_select "p", text: "Before", count: 0
      assert_select "p", text: "space horror"
    end
    assert_select "li:last-child dd" do
      assert_select "p", text: "After", count: 0
      assert_select "p", text: "John Hurt"
    end
  end

  it "explains when no changes are recorded" do
    assign_entries([])

    render

    assert_select "main p", text: "No changes recorded yet."
  end
end
