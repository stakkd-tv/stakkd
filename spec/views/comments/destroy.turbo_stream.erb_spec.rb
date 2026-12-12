require "rails_helper"

RSpec.describe "comments/destroy.turbo_stream.erb", type: :view do
  let(:record) { FactoryBot.create(:movie) }
  let(:author) { FactoryBot.create(:user, :confirmed) }
  let(:comment) { record.comments.create!(user: author, body: "Original text") }

  it "replaces a retained comment's content with a placeholder" do
    def view.current_user = nil
    record.comments.create!(user: author, parent: comment, body: "Surviving reply")
    comment.remove!

    render template: "comments/destroy", formats: [:turbo_stream], locals: {
      comment: Comment.with_thread_context.find(comment.id), removed: [], parent: nil
    }

    assert_select "turbo-stream[action=replace][target=?] p", "content_comment_#{comment.id}", text: "Comment deleted"
    assert_select "turbo-stream[target=?]", "reply_branch_comment_#{comment.id}", count: 0
  end

  it "removes a leaf and every pruned article" do
    reply = record.comments.create!(user: author, parent: comment, body: "Last reply")
    comment.remove!
    removed = reply.remove!

    render template: "comments/destroy", formats: [:turbo_stream], locals: {comment: nil, removed:, parent: nil}

    assert_select "turbo-stream[action=remove][target=?]", "comment_#{comment.id}"
    assert_select "turbo-stream[action=remove][target=?]", "comment_#{reply.id}"
  end
end
