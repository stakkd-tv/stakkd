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

  it "keeps the reaction summary and icon-only picker after the author's comment actions" do
    record = FactoryBot.create(:franchise)
    author = FactoryBot.create(:user, :confirmed)
    reader = FactoryBot.create(:user, :confirmed)
    def view.current_user = nil
    allow(view).to receive(:current_user).and_return(author)
    comment = record.comments.create!(user: author, body: "Updated text")
    comment.reactions.create!(user: author, kind: :heart)
    comment.reactions.create!(user: reader, kind: :heart)

    render template: "comments/update", formats: [:turbo_stream], locals: {comment: Comment.with_thread_context.find(comment.id)}

    assert_select "turbo-stream[action=replace][target=?]", "content_comment_#{comment.id}" do
      assert_select "a.btn + a.btn + button.btn + .ms-auto[data-controller=comment-reactions]" do
        assert_select "button[aria-label=React] i.ph.ph-smiley"
        assert_select "[aria-label='Reaction counts'] + button[aria-label=React][popovertarget=reaction_picker_comment_#{comment.id}]", text: ""
        assert_select ".comment-reaction-count[data-reaction-kind=heart][data-selected=true]:not([hidden]) [data-reaction-count]", text: "2"
        assert_select ".comment-reaction-count[data-reaction-kind=like][hidden]"
        assert_select "[id=reaction_picker_comment_#{comment.id}][popover]" do
          assert_select "button[data-reaction-kind]", count: 8
          assert_select "button[data-reaction-kind=heart][aria-pressed=true] [data-reaction-count]", text: "2"
          assert_select "button[data-reaction-kind=like][aria-pressed=false] [data-reaction-count]", text: "0"
        end
      end
    end
  end
end
