require "rails_helper"

RSpec.describe "comments/create.turbo_stream.erb", type: :view do
  let(:record) { FactoryBot.create(:movie) }
  let(:author) { FactoryBot.create(:user, :confirmed) }

  before do
    def view.current_user = nil
    allow(view).to receive(:current_user).and_return(author)
  end

  it "prepends the new comment and clears the movie composer" do
    comment = record.comments.create!(user: author, body: "New comment")
    form = view.new_comment_form(record)
    render template: "comments/create", formats: [:turbo_stream], locals: {
      comment: Comment.with_thread_context.find(comment.id), record:, parent: nil, form:, first_replies: nil
    }

    assert_select "turbo-stream[action=prepend][target=?] article#comment_#{comment.id}", "comments_movie_#{record.id}"
    assert_select "turbo-stream[action=replace][target=?] textarea", form.fetch(:frame_id), text: ""
  end

  it "appends to an open branch or renders the first page for a closed branch" do
    parent = record.comments.create!(user: author, body: "Parent")
    reply = record.comments.create!(user: author, parent:, body: "Reply")
    form = view.reply_comment_form(parent.id)
    render template: "comments/create", formats: [:turbo_stream], locals: {
      comment: Comment.with_thread_context.find(reply.id), record:, parent:, form:,
      first_replies: parent.replies.with_thread_context.paginate(page: 1, per_page: Comment::PER_PAGE)
    }

    assert_select "turbo-stream[action=append] article#comment_#{reply.id}"
    assert_select "turbo-stream[action=replace][target=?] turbo-frame[id=?] article#comment_#{reply.id}",
      "load_replies_comment_#{parent.id}", "replies_comment_#{parent.id}"
    assert_select "turbo-stream[action=replace][target=?] div[id=?] article",
      "load_replies_comment_#{parent.id}", "posted_replies_comment_#{parent.id}", count: 0
    assert_select "turbo-stream[action=update][target=?]", form.fetch(:frame_id)
  end

  it "shows a reply beyond the first page once, after the continuation" do
    parent = record.comments.create!(user: author, body: "Parent")
    Comment::PER_PAGE.times { record.comments.create!(user: author, parent:, body: "Earlier reply") }
    reply = record.comments.create!(user: author, parent:, body: "Newest reply")
    first_replies = parent.replies.order(:created_at, :id).with_thread_context.paginate(page: 1, per_page: Comment::PER_PAGE)
    render template: "comments/create", formats: [:turbo_stream], locals: {
      comment: Comment.with_thread_context.find(reply.id), record:, parent:, form: view.reply_comment_form(parent.id), first_replies:
    }

    assert_select "turbo-stream[action=replace][target=?]", "load_replies_comment_#{parent.id}" do
      assert_select "turbo-frame[id=?] article", "replies_comment_#{parent.id}", count: 20
      assert_select "turbo-frame[id=?] a[href=?]", "load_more_replies_comment_#{parent.id}", replies_comment_path(parent, page: 2)
      assert_select "div[id=?] article#comment_#{reply.id}", "posted_replies_comment_#{parent.id}"
      assert_select "article#comment_#{reply.id}", count: 1
    end
  end
end
