require "rails_helper"
require_relative "../shared_examples/comments"
require_relative "../shared_examples/rating_summary"
require_relative "../shared_examples/collection_actions"
require_relative "../shared_examples/rating_controls"

RSpec.describe "shows/show", type: :view do
  let(:country) { FactoryBot.create(:country) }
  let(:posters) { [] }
  let(:backgrounds) { [] }
  let(:logos) { [] }
  let(:videos) { [] }
  let(:alternative_names) { {} }
  let(:imdb_id) { nil }
  let(:has_franchise) { false }
  let(:watch_status) { :none }
  let(:stacks_with_previews) { {} }
  let(:stacks_next_page) { nil }
  let(:watchlisted) { false }

  let(:community_scores) { [] }

  before(:each) do
    assign(:collection_statuses, {})
    assign(:rating_scores, {})
    assign(:collection_status, :none)
    def view.authenticated? = false
    def view.current_user = nil
    show = FactoryBot.create(
      :show,
      country:,
      original_title: "Original Title",
      translated_title: "Translated Title",
      overview: "This is overview",
      status: "ended",
      type: "series",
      homepage: "https://google.com",
      imdb_id:,
      posters:,
      backgrounds:,
      logos:,
      videos:,
      genres: [FactoryBot.create(:genre, name: "Action")]
    )
    FactoryBot.create(:cast_member, record: show, person: FactoryBot.build(:person, translated_name: "John Doe"), character: "Bob")
    gallery_presenter = Galleries::Presenter.new(show)
    if has_franchise
      franchise = FactoryBot.create(:franchise, translated_title: "Franchise Title")
      FactoryBot.create(:franchise_item, record: show, franchise:)
    end
    community_scores.each { |score| FactoryBot.create(:rating, item: show, score:) }
    @show = Show.with_rating_summary.includes(:genres, :taglines, :keywords, :companies, :franchise, :ordered_seasons, :seasons_without_specials).find(show.id)
    assign(:show, @show)
    assign(:comments, @show.discussion_comments)
    assign(:rating_chart, RatingChartPresenter.new(@show))
    assign(:alternative_names, alternative_names)
    assign(:gallery_presenter, gallery_presenter)
    assign(:cast_members, CastMembers::Show.new(@show).cast_members)
    assign(:watch_status, watch_status)
    assign(:season_watch_statuses, {})
    assign(:stacks_with_previews, stacks_with_previews)
    assign(:stacks_next_page, stacks_next_page)
    assign(:watchlisted, watchlisted)
    assign(:watchlisted_seasons, [])
  end

  it "renders attributes in <p>" do
    render
    expect(rendered).to match(/Translated Title/)
    expect(rendered).to match(/This is overview/)
    expect(rendered).to match(/Ended/)
    expect(rendered).to match(/Series/)
    assert_select "a[href='https://google.com']"
  end

  it "renders the genres" do
    render
    assert_select "a.rounded-full", text: "Action"
  end

  it "renders the cast members" do
    render
    assert_select "p", text: "John Doe"
    assert_select "small", text: "Bob"
    assert_select "a[href='#{cast_show_path(@show)}']"
  end

  it "renders the seasons" do
    season = FactoryBot.create(:season, show: @show, number: 1, translated_name: "Season 1")
    FactoryBot.create(:episode, season:)
    assign(:watchlisted_seasons, [season])
    render
    assert_select "#seasons" do
      assert_select "h4", text: "1 Season"
      assert_select "a[href=?]", new_show_season_path(@show), text: "New season"
      assert_select "p", text: "Specials"
      assert_select "small", text: "0 episodes"
      assert_select "a[href='#{show_season_path(@show.ordered_seasons.first, show_id: @show)}']"
      assert_select "p", text: "Season 1"
      assert_select "small", text: "1 episode"
      assert_select "a[href='#{show_season_path(season, show_id: @show)}']"
      assert_select "a.relative>i.ph-fill.ph-bookmark", count: 1
    end
  end

  context "when numbered seasons have ratings" do
    before do
      @rated_season = FactoryBot.create(:season, show: @show, translated_name: 'A "title" <script> & more')
      FactoryBot.create(:season, show: @show, number: 2, translated_name: "Season 2")
      FactoryBot.create(:rating, item: @rated_season, score: 8)
    end

    it "renders a collapsed disclosure between the season header and cards" do
      render

      assert_select "#seasons > div:first-child + details.content-disclosure:not([open]):has(+ .grid)" do
        assert_select "summary" do
          assert_select "span.font-domine", text: "Season ratings"
          assert_select "span", text: "1 of 2 seasons rated"
          assert_select "span", text: "View chart"
          assert_select "span", text: "Hide chart"
          assert_select "[aria-hidden='true'] i.ph.ph-chart-line"
          assert_select "i.ph-fill.ph-caret-down.disclosure-chevron[aria-hidden='true']"
        end
      end
    end

    it "escapes point titles and passes chart data and score bounds to the controller" do
      render

      assert_select "details[data-controller='rating-chart']", count: 1 do |charts|
        expect(JSON.parse(charts.first["data-rating-chart-bounds-value"])).to eq(Rating::SCORES.minmax)
        points = JSON.parse(charts.first["data-rating-chart-points-value"])
        expect(points.first).to eq(
          "number" => 1, "title" => 'Season 1 · A "title" <script> & more',
          "average" => 8.0, "count" => 1,
          "path" => show_season_path(@rated_season, show_id: @show)
        )
        assert_select "script", count: 0
      end
    end

    it "renders the rated item in the searchable inspector with its score and detail link" do
      render

      assert_select "select[data-controller='slim-select'][data-rating-chart-target='item']" do
        assert_select "option", count: 1, text: 'Season 1 · A "title" <script> & more'
      end
      assert_select "select[data-slim-select-searchable-value='false']", count: 0
      assert_select "[data-rating-chart-target='link'][href=?]", show_season_path(@rated_season, show_id: @show), text: 'Season 1 · A "title" <script> & more'
      assert_select "[data-rating-chart-target='summary']", text: "8.0 / 10 · 1 rating"
    end
  end

  context "when numbered seasons have no ratings" do
    it "hides the disclosure even when the show and Specials have ratings" do
      FactoryBot.create(:season, show: @show)
      FactoryBot.create(:rating, item: @show, score: 8)
      FactoryBot.create(:rating, item: @show.seasons.find_by!(number: 0), score: 9)

      render

      assert_select "[data-controller='rating-chart']", count: 0
    end
  end

  it "renders the add to history button when authenticated" do
    allow(view).to receive(:authenticated?).and_return(true)
    def view.current_user = FactoryBot.build_stubbed(:user)
    FactoryBot.create(:season, :with_premiere_date, show: @show)
    render
    assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_path(@show)}']"
    assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_path(@show)}'][disabled]", count: 0
  end

  it "renders the add to stack button when authenticated" do
    allow(view).to receive(:authenticated?).and_return(true)
    def view.current_user = FactoryBot.build_stubbed(:user)
    season = FactoryBot.create(:season, :with_premiere_date, show: @show)
    render
    assert_select "button[title='Add to stack'][data-stack-button-add-to-stack-url-value='#{add_to_stack_show_path(@show)}']"
    assert_select "button[title='Add to stack'][data-stack-button-add-to-stack-url-value='#{add_to_stack_show_season_path(@show, season)}']"
  end

  it "does not render the add to stack button when not authenticated" do
    allow(view).to receive(:authenticated?).and_return(false)
    season = FactoryBot.create(:season, :with_premiere_date, show: @show)
    render
    assert_select "button[title='Add to stack'][data-stack-button-add-to-stack-url-value='#{add_to_stack_show_path(@show)}']", count: 0
    assert_select "button[title='Add to stack'][data-stack-button-add-to-stack-url-value='#{add_to_stack_show_season_path(@show, season)}']", count: 0
  end

  context "when the show is completed" do
    let(:watch_status) { :completed }

    it "renders the add to history button in a disabled state" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_path(@show)}'][data-status='completed']"
    end
  end

  context "when the show is not completed" do
    let(:watch_status) { :none }

    it "renders the add to history button" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_path(@show)}'][data-status='none']"
    end
  end

  context "when the show has no release date" do
    it "renders the add to history button in a disabled state" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_path(@show)}'][disabled]", count: 1
    end
  end

  context "when there are seasons" do
    before do
      @season = FactoryBot.create(:season, show: @show)
      @season_watch_statuses = {@season => :completed}
      assign(:season_watch_statuses, @season_watch_statuses)
    end

    it "renders the add to history buttons for each season with the correct status when authenticated" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[title='Add to history'][data-history-button-add-to-history-url-value='#{add_to_history_show_season_path(@show, @season)}'][data-status='completed']"
    end
  end

  context "when the show has creators" do
    before do
      job = FactoryBot.create(:job, name: Job::CREATOR)
      @person = FactoryBot.create(:person, translated_name: "John Doe")
      FactoryBot.create(:crew_member, job:, person: @person, record: @show)
      @person2 = FactoryBot.create(:person, translated_name: "Chris Doe")
      FactoryBot.create(:crew_member, job:, person: @person2, record: @show)
    end

    it "renders the creators" do
      render
      assert_select "p", text: "Creators:"
      assert_select "a", text: "John Doe"
      assert_select "a", text: "Chris Doe"
    end
  end

  context "when the show has no creators" do
    it "does not render the creators" do
      render
      assert_select "p", text: "Creators:", count: 0
    end
  end

  context "when there are alternative names" do
    let(:country) { FactoryBot.create(:country) }
    let(:names) { FactoryBot.build_list(:alternative_name, 1, type: "Test type") }
    let(:alternative_names) { {country => names} }

    it "renders the alternative names" do
      render
      assert_select 'details.content-disclosure[aria-label="Alternative names"]' do
        assert_select "summary span", text: "Alternative names"
        assert_select ".disclosure-icon i.ph.ph-translate"
        assert_select "summary span", text: "1 name across 1 country"
        assert_select "p", text: country.translated_name
        assert_select "li p", text: names.first.name
        assert_select "li p", text: names.first.type
      end
    end
  end

  context "when there are no alternative names" do
    it "does not render the alternative names section" do
      render
      assert_select 'details[aria-label="Alternative names"]', count: 0
    end
  end

  context "when the show has a background" do
    let(:backgrounds) { [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")] }

    it "renders the background header" do
      render
      assert_select "img[class='w-full min-h-96 object-cover blur-xs'][src*='300x450.png']"
    end

    it "renders the backgrounds section" do
      render
      assert_select "label", text: "Backgrounds"
      assert_select "img[src*='300x450.png']", count: 2
    end
  end

  context "when the show has a poster" do
    let(:posters) { [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")] }

    it "renders the posters section" do
      render
      assert_select "label", text: "Posters"
      assert_select "img[src*='300x450.png']", count: 2 # One for poster, the other in the gallery section
    end
  end

  context "when the show has a logo" do
    let(:logos) { [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")] }

    it "renders the posters section" do
      render
      assert_select "label", text: "Logos"
      assert_select "img[src*='300x450.png']", count: 1
    end
  end

  context "when the show has a video" do
    let(:videos) { [FactoryBot.build(:video, thumbnail_url: "/example.png").tap { it.save(validate: false) }] }

    it "renders the posters section" do
      render
      assert_select "label", text: "Videos"
      assert_select "img[src='/example.png']", count: 1
    end
  end

  context "when there is an IMDb URL" do
    let(:imdb_id) { "tt1234567" }

    it "renders the IMDb link" do
      render
      assert_select "a.link-imdb[aria-label='IMDb'][href='https://www.imdb.com/title/#{imdb_id}/'] i.si.si-imdb"
    end
  end

  context "when there is no IMDb URL" do
    it "does not render the IMDb link" do
      render
      assert_select "a.link-imdb", count: 0
    end
  end

  context "when the show has a franchise" do
    let(:has_franchise) { true }

    it "renders the franchise title" do
      render
      assert_select "p", text: "PART OF THE"
      assert_select "p", text: "Franchise Title"
      assert_select "p", text: "FRANCHISE"
      assert_select "a[href='#{franchise_path(Franchise.last)}']"
    end
  end

  context "when the show does not have a franchise" do
    let(:has_franchise) { false }

    it "does not render the franchise cta" do
      render
      assert_select "p", text: "PART OF THE", count: 0
      assert_select "p", text: "FRANCHISE", count: 0
    end
  end

  context "when the show has some stacks" do
    let(:stack) { FactoryBot.create(:stack, name: "Amazing Stack") }
    let(:stack_items) { [FactoryBot.create(:stack_item, item: @show)] }
    let(:stacks_with_previews) { {stack => stack_items} }

    it "renders the top stacks section" do
      render
      assert_select "h4", text: "Top stacks:"
      assert_select "turbo-frame[id='top_stacks']" do
        assert_select "h6", text: "Amazing Stack"
      end
    end

    context "when more stacks can be loaded" do
      let(:stacks_next_page) { 2 }

      it "renders the load more button" do
        render
        assert_select "turbo-frame[id='load_more_top_stacks']" do
          assert_select "a[href='#{load_more_top_stacks_show_path(@show, page: 2)}']"
        end
      end
    end

    context "when no more stacks can be loaded" do
      it "does not render the load more button" do
        render
        assert_select "turbo-frame[id='load_more_top_stacks']", count: 0
      end
    end
  end

  context "when the shows does not have any stacks" do
    let(:stacks_with_previews) { {} }

    it "does not render the top stacks section" do
      render
      assert_select "h4", text: "Top stacks:", count: 0
    end
  end

  context "when the show is watchlisted" do
    let(:watchlisted) { true }

    it "renders the add to watchlist button in active state" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[data-controller='watchlist-button'][data-watchlist-button-record-path-value='#{view.polymorphic_record_path(@show, nil)}']", count: 1 do
        assert_select "i.ph-fill.ph-bookmark"
        assert_select "i.ph-fill.ph-bookmark.hidden\\!", count: 0
        assert_select "i.ph.ph-bookmark.hidden\\!"
      end
    end
  end

  context "when the show is not watchlisted" do
    let(:watchlisted) { false }

    it "renders the add to watchlist button in inactive state" do
      allow(view).to receive(:authenticated?).and_return(true)
      def view.current_user = FactoryBot.build_stubbed(:user)
      render
      assert_select "button[data-controller='watchlist-button'][data-watchlist-button-record-path-value='#{view.polymorphic_record_path(@show, nil)}']", count: 1 do
        assert_select "i.ph-fill.ph-bookmark.hidden\\!"
        assert_select "i.ph.ph-bookmark"
        assert_select "i.ph.ph-bookmark.hidden\\!", count: 0
      end
    end
  end

  it_behaves_like "collection action buttons" do
    let(:collection_record) { @show }
  end

  it_behaves_like "collection action buttons" do
    let(:collection_record) { @show.ordered_seasons.first }
  end

  it_behaves_like "an inline rating picker" do
    let(:rating_record) { @show }
  end

  it_behaves_like "an image rating button" do
    let(:rating_record) { @show.ordered_seasons.first }
  end

  it_behaves_like "a media page rating summary", 2

  it_behaves_like "a record discussion view" do
    let(:discussed_record) { @show }
  end
end
