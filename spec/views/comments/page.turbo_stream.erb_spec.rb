require "rails_helper"

RSpec.describe "comments/page.turbo_stream.erb", type: :view do
  let(:comments) { [Comment.instantiate("id" => 43, "body" => "More discussion", "deleted_at" => nil)] }
  let(:list_id) { "replies_comment_42" }
  let(:load_more_id) { "load_more_replies_comment_42" }
  let(:next_path) { replies_comment_path(42, page: 3) }

  def render_page
    render template: "comments/page", formats: [:turbo_stream], locals: {comments:, list_id:, load_more_id:, next_path:}
  end

  it "appends only to the requested branch and replaces its continuation" do
    render_page

    assert_select "turbo-stream[action=append][target=?] article#comment_43", list_id
    assert_select "turbo-stream[action=replace][target=?]", load_more_id do
      assert_select "turbo-frame[id=?] a[href=?][data-turbo-stream='true']", load_more_id, next_path, text: "Load more"
    end
    assert_select "turbo-stream", count: 2
  end

  context "when the branch has no more replies" do
    let(:next_path) { nil }

    it "removes the continuation after appending the final page" do
      render_page

      assert_select "turbo-stream[action=append][target=?] article#comment_43", list_id
      assert_select "turbo-stream[action=remove][target=?]", load_more_id
      assert_select "turbo-stream[action=replace]", count: 0
    end
  end
end
