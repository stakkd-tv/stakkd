require "rails_helper"

RSpec.describe "users/comments/index.turbo_stream.erb", type: :view do
  let(:user) { FactoryBot.create(:user) }
  let(:comment) { FactoryBot.create(:franchise).comments.create!(user:, body: "**Another comment**") }

  before do
    assign(:user, user)
    comment
    assign(:comments, user.comments.top_level.paginate(page: 1, per_page: 1))
  end

  it "appends the batch to the existing comment list" do
    render

    assert_select "turbo-stream[action='append'][target='profile_comments']" do
      assert_select "li#profile_row_comment_#{comment.id} article#comment_#{comment.id}" do
        assert_select "[data-markdown-renderer-markdown-value=?]", comment.body
      end
    end
  end

  it "removes the loader after the last batch" do
    render

    assert_select "turbo-stream[action='remove'][target='load_more_profile_comments']"
  end

  it "replaces the loader when another batch is available" do
    comment.record.comments.create!(user:, body: "An older comment", created_at: 1.day.ago)

    render

    assert_select "turbo-stream[action='replace'][target='load_more_profile_comments']" do
      assert_select "turbo-frame#load_more_profile_comments[loading='lazy'][src=?]",
        user_comments_path(user, page: 2, format: :turbo_stream)
    end
  end
end
