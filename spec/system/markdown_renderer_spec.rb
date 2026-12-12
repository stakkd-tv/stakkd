# frozen_string_literal: true

require "rails_helper"

RSpec.feature "Markdown Rendering", type: :system, js: true do
  before do
    markdown = <<~MARKDOWN
      <div align="center" class="bogus">Div centered</div>
      <p align="center" class="bogus">P centered</p>
      <img align="center" onerror="alert('error')" src="https://github.com/crxssed7.png"/>
      <center>Hello</center>
      <picture><source media="media" height="24px" onerror="alert('error')"></picture>
      <script>console.error('error')</script>

      **@MiXeD** and @NoSuchUser. `@Code` and [@Link](/about).
      An email a@Email.example and a URL https://example.test/@URL.
      Escaped \\@Escaped and &#64;Entity. ||@Spoiler||
    MARKDOWN
    @user = FactoryBot.create(:user, :confirmed, biography: markdown)
  end

  scenario "Rendering markdown" do
    visit user_path(@user)
    expect(page).to have_css "div.rendered-markdown"
    within("div.rendered-markdown") do
      # Unsafe attributes are stripped, safe ones are kept
      expect(page).not_to have_css("[class='bogus']")
      expect(page).not_to have_css("[onerror]")
      expect(page).to have_css("div[align='center']")
      expect(page).to have_css("p[align='center']")
      expect(page).to have_css("img[align='center'][src='https://github.com/crxssed7.png']")
      expect(page).to have_css("picture", visible: false)
      expect(page).to have_css("source[media='media']", visible: false)

      # Script tags are removed entirely
      expect(page).not_to have_css("script", visible: false)

      # Safe/expected content is rendered
      expect(page).to have_text("Hello")
      expect(page).to have_text("Div centered")
      expect(page).to have_text("P centered")

      # Ensure allowed structure still exists
      expect(page).to have_css("center", text: "Hello")

      expect(page).to have_css("strong a[href='/users/MiXeD']", text: "@MiXeD")
      expect(page).to have_link("@NoSuchUser", href: "/users/NoSuchUser")
      expect(page).to have_css(".spoiler a[href='/users/Spoiler']", text: "@Spoiler", visible: :all)
      expect(page).to have_link("@Link", href: "/about")
      %w[Code Link Email URL Escaped Entity].each do |username|
        expect(page).not_to have_css("a[href='/users/#{username}']", visible: :all)
      end
    end
  end

  scenario "Links mentions in the biography preview" do
    sign_in(@user)
    visit user_settings_path

    find(".editor-toolbar .preview").click

    within(".editor-preview-active") do
      expect(page).to have_link("@MiXeD", href: "/users/MiXeD")
      expect(page).to have_link("@NoSuchUser", href: "/users/NoSuchUser")
      expect(page).not_to have_css("a[href='/users/Escaped']")
    end
  end

  scenario "Links comment previews and navigates from a nested reply to a profile" do
    movie = FactoryBot.create(:movie)
    target = FactoryBot.create(:user, :confirmed, username: "ScreenName")
    comment = movie.comments.create!(user: @user, body: "A comment")
    reply = movie.comments.create!(user: @user, parent: comment, body: "@screenName and @NoSuchUser")
    sign_in(@user)
    visit movie_path(movie)

    find(".CodeMirror").click
    page.send_keys("**@screenName** and @NoSuchUser")
    find(".editor-toolbar .preview").click
    within(".editor-preview-active") do
      expect(page).to have_link("@screenName", href: "/users/screenName")
      expect(page).to have_link("@NoSuchUser", href: "/users/NoSuchUser")
    end

    within("#reply_branch_comment_#{comment.id}") { click_link "Load replies" }
    within("#content_comment_#{reply.id} .comment-body") do
      expect(page).to have_link("@NoSuchUser", href: "/users/NoSuchUser")
      click_link "@screenName"
    end
    expect(page).to have_current_path("/users/screenName")
    expect(page).to have_css("h1", text: target.username)
  end
end
