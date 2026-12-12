require "rails_helper"

RSpec.feature "Profile comments load more", type: :system, js: true do
  scenario "scrolling appends older comments in order until the list is exhausted" do
    stub_const("Comment::PER_PAGE", 4)
    user = FactoryBot.create(:user)
    record = FactoryBot.create(:franchise)
    timestamp = Time.current
    comments = Array.new(10) { record.comments.create!(user:, body: "A profile comment", created_at: timestamp) }
    page.current_window.resize_to(1200, 400)

    visit user_comments_path(user)
    expect(page).to have_css("#profile_comments article", count: 4)

    [comments[2], comments.first].each do |comment|
      scroll_to find("#profile_comments"), align: :bottom
      expect(page).to have_css("#comment_#{comment.id}")
    end

    expect(page).to have_no_css("#load_more_profile_comments", visible: :all)
    expect(page.all("#profile_comments article").map { |entry| entry[:id] }).to eq(comments.reverse.map { |comment| "comment_#{comment.id}" })
  end
end
