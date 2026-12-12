require "rails_helper"

RSpec.describe "comments/update.turbo_stream.erb", type: :view do
  it "replaces the edited content and clears the form without replacing the reply branch" do
    record = FactoryBot.create(:movie)
    author = FactoryBot.create(:user, :confirmed)
    def view.current_user = nil
    allow(view).to receive(:current_user).and_return(author)
    comment = record.comments.create!(user: author, body: "Original text", created_at: 1.minute.ago)
    comment.update!(body: "**Updated text**")

    render template: "comments/update", formats: [:turbo_stream], locals: {comment: Comment.with_thread_context.find(comment.id)}

    assert_select "turbo-stream[action=replace][target=?]", "content_comment_#{comment.id}" do
      assert_select "[data-markdown-renderer-markdown-value=?]", comment.body
      assert_select "span", text: "· edited"
      assert_select "button.cursor-pointer[data-controller='deletion-button'][data-deletion-button-delete-record-url-value=?][data-deletion-button-turbo-stream-value='true']",
        comment_path(comment), text: "Delete"
    end
    assert_select "turbo-stream[action=update][target=?]", "edit_comment_#{comment.id}"
    assert_select "turbo-stream[target=?]", "reply_branch_comment_#{comment.id}", count: 0
  end
end
