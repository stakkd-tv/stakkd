require "rails_helper"

RSpec.describe "comments/page.turbo_stream.erb", type: :view do
  let(:record) { FactoryBot.create(:franchise) }
  let(:author) { FactoryBot.create(:user) }
  let(:comment) { record.comments.create!(user: author, body: "More discussion") }
  let(:comments) { Comment.with_thread_context.where(id: comment.id) }

  before { def view.current_user = nil }
  let(:list_id) { "replies_comment_42" }
  let(:load_more_id) { "load_more_replies_comment_42" }
  let(:next_path) { replies_comment_path(42, page: 3) }
  let(:parent) { nil }

  def render_page
    render template: "comments/page", formats: [:turbo_stream], locals: {comments:, list_id:, load_more_id:, next_path:, parent:}
  end

  it "appends only to the requested branch and replaces its continuation" do
    render_page

    assert_select "turbo-stream[action=append][target=?] article#comment_#{comment.id}", list_id
    assert_select "turbo-stream[action=replace][target=?]", load_more_id do
      assert_select "turbo-frame[id=?] a[href=?][data-turbo-stream='true']", load_more_id, next_path, text: "Load more"
    end
    assert_select "turbo-stream", count: 2
  end

  shared_examples "read-only reaction counts" do
    it "shows counts for the appended comment without a reaction trigger or picker" do
      comment.reactions.create!(user: author, kind: :like)

      render_page

      assert_select "turbo-stream[action=append][target=?] article#comment_#{comment.id}", list_id do
        assert_select ".comment-reaction-count[data-reaction-kind=like] [data-reaction-count]", text: "1"
        assert_select ".comment-reaction-trigger, .comment-reaction-picker", count: 0
      end
    end
  end

  context "when signed out" do
    it_behaves_like "read-only reaction counts"
  end

  context "when signed in with an unconfirmed account" do
    before { allow(view).to receive(:current_user).and_return(author) }

    it_behaves_like "read-only reaction counts"
  end

  context "when loading replies" do
    let(:parent) { comment }

    it "removes the previously posted copy before appending the paginated reply" do
      render_page

      assert_select "turbo-stream[action=remove][targets=?]", "#posted_#{list_id} > #comment_#{comment.id}"
      assert_select "turbo-stream[action=append][target=?] article#comment_#{comment.id}", list_id
    end

    context "when the reply page is empty" do
      let(:comments) { Comment.none }
      let(:next_path) { nil }

      it "removes the continuation without targeting posted replies" do
        render_page

        assert_select "turbo-stream[action=remove][targets]", count: 0
        assert_select "turbo-stream[action=remove][target=?]", load_more_id
      end
    end
  end

  context "when the branch has no more replies" do
    let(:next_path) { nil }

    it "removes the continuation after appending the final page" do
      render_page

      assert_select "turbo-stream[action=append][target=?] article#comment_#{comment.id}", list_id
      assert_select "turbo-stream[action=remove][target=?]", load_more_id
      assert_select "turbo-stream[action=replace]", count: 0
    end
  end
end
