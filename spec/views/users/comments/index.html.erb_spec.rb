require "rails_helper"

RSpec.describe "users/comments/index.html.erb", type: :view do
  let(:user) { FactoryBot.create(:user, username: "bob") }
  let(:current_user) { nil }

  before do
    allow(view).to receive(:params).and_return({controller: "users/comments", action: "index"})
    def view.current_user = @current_user
    assign(:current_user, current_user)
    assign(:user, user)
    assign(:comments, user.comments.paginate(page: 1, per_page: 20))
  end

  it "renders the profile owner's heading" do
    render
    assert_select "h1", text: "bob"
    assert_select "h4", text: "bob's comments"
    expect(CGI.unescapeHTML(view.content_for(:title))).to eq("Stakkd - bob's Comments")
  end

  it "renders navigation with only Comments active" do
    render
    assert_select "nav[aria-label='User profile']" do
      assert_select "a[data-active='true']", count: 1
      assert_select "a[data-active='true'][href=?]", user_comments_path(user), text: "Comments"
    end
  end

  it "renders an empty state when there are no comments" do
    render
    assert_select "p", text: "No comments yet."
  end

  it "renders the lazy frame after the initial comments when another batch is available" do
    comment = FactoryBot.create(:franchise).comments.create!(user:, body: "A comment")
    comment.record.comments.create!(user:, body: "Another comment", created_at: 1.day.ago)
    assign(:comments, user.comments.top_level.paginate(page: 1, per_page: 1))

    render

    assert_select "#profile_comments article#comment_#{comment.id}"
    assert_select "#profile_comments + turbo-frame#load_more_profile_comments[loading='lazy'][src=?]",
      user_comments_path(user, page: 2, format: :turbo_stream)
  end

  it "renders comment Markdown above the record name and context, with a date and edit indicator" do
    episode = FactoryBot.create(:episode, translated_name: "Forks")
    timestamp = Time.zone.local(2026, 12, 7, 12)
    comment = episode.comments.create!(user:, body: "An **edited** comment", created_at: timestamp, updated_at: timestamp + 1.hour)
    assign(:comments, user.comments.paginate(page: 1, per_page: 20))

    render

    assert_select "article#comment_#{comment.id}" do
      assert_select "time[datetime=?]", comment.created_at.iso8601, text: "7 Dec 2026"
      assert_select "span", text: "· edited"
      assert_select ".rendered-markdown[data-controller='markdown-renderer'][data-markdown-renderer-markdown-value=?]", comment.body
      assert_select ".rendered-markdown + a" do
        assert_select "p", text: "Comments on Forks"
        assert_select "p", text: "#{episode.show.translated_title} · S#{episode.season.number} E#{episode.number}"
      end
    end
  end

  it "links to the discussion for each record type with its matching Phosphor icon" do
    episode = FactoryBot.create(:episode)
    show = episode.show
    season = episode.season
    movie = FactoryBot.create(:movie)
    franchise = FactoryBot.create(:franchise)
    person = FactoryBot.create(:person)
    company = FactoryBot.create(:company)
    records = {
      movie => [movie_path(movie), "video-camera"],
      show => [show_path(show), "television"],
      season => [show_season_path(season, show_id: show), "television"],
      episode => [show_season_episode_path(episode, show_id: show, season_id: season), "play"],
      franchise => [franchise_path(franchise), "toolbox"],
      person => [person_path(person), "person"],
      company => [company_path(company), "building"]
    }
    comments = records.keys.map { |record| record.comments.create!(user:, body: "A comment about this record") }
    assign(:comments, user.comments.paginate(page: 1, per_page: 20))

    render

    comments.each do |comment|
      path, icon = records.fetch(comment.record)
      assert_select "article#comment_#{comment.id} a[href=?][data-turbo-frame='_top']", "#{path}#comments" do
        assert_select "[aria-hidden='true'] i.ph-fill.ph-#{icon}"
      end
    end
  end

  context "when viewing your own profile" do
    let(:current_user) { user }

    it "renders the personal heading" do
      render
      assert_select "h4", text: "Your comments"
    end

    it "renders comments without comment actions" do
      comment = FactoryBot.create(:franchise).comments.create!(user:, body: "My comment")
      assign(:comments, user.comments.paginate(page: 1, per_page: 20))

      render

      assert_select "article#comment_#{comment.id}" do
        assert_select "button, form, turbo-frame", count: 0
      end
    end
  end
end
