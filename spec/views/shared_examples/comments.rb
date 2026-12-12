RSpec.shared_examples "a record discussion view" do
  let(:discussion_key) { "#{discussed_record.model_name.param_key}_#{discussed_record.id}" }
  let(:heading_id) { "comments_heading_#{discussion_key}" }

  it "renders comments with a load replies link and leaves the replies unloaded" do
    author = FactoryBot.create(:user, :confirmed)
    author.profile_picture.attach(Rack::Test::UploadedFile.new("spec/support/assets/400x400.png", "image/png"))
    root = discussed_record.comments.create!(user: author, body: "**A comment**")
    reply = discussed_record.comments.create!(user: author, parent: root, body: "A nested reply")
    assign(:comments, discussed_record.discussion_comments)

    render

    assert_select "section[aria-labelledby=?]", heading_id do
      assert_select "article#comment_#{root.id}" do
        assert_select "a", text: author.username
        assert_select "img.comment-avatar.rounded-full[src*='400x400.png'][alt='']"
        assert_select ".comment-body.bg-background-darker.px-4.py-3[data-markdown-renderer-markdown-value=?]", root.body
        assert_select "turbo-frame[id=?] a[href=?]", "reply_branch_comment_#{root.id}", replies_comment_path(root), text: "Load replies"
        assert_select "a", text: "Reply", count: 0
        assert_select "a", text: "Edit", count: 0
        assert_select "p", text: /Replied to/, count: 0
      end
      assert_select "article#comment_#{reply.id}", count: 0
      assert_select "turbo-frame#load_more_comments_#{discussion_key}", count: 0
    end
  end

  it "renders the next-page frame only when more comments are available" do
    author = FactoryBot.create(:user)
    21.times { discussed_record.comments.create!(user: author, body: "A comment") }
    assign(:comments, discussed_record.discussion_comments)

    render

    assert_select "turbo-frame#comments_#{discussion_key} article", count: 20
    assert_select "turbo-frame#load_more_comments_#{discussion_key} a[href=?][data-turbo-stream='true']",
      comments_path(record_type: discussed_record.class.polymorphic_name, record_id: discussed_record.id, page: 2), text: "Load more"
  end

  it "shows the sign-in prompt within the record's comments section for guests" do
    render

    assert_select "section[aria-labelledby=?]", heading_id do
      assert_select "h4[id=?]", heading_id, text: "Comments"
      assert_select "turbo-frame[id=?] a[href=?]", "comment_composer_#{discussion_key}", new_session_path, text: "Log in"
      assert_select "textarea", count: 0
    end
  end

  it "renders the compact composer for the current record for active users" do
    allow(view).to receive(:authenticated?).and_return(true)
    allow(view).to receive(:current_user).and_return(FactoryBot.build_stubbed(:user, :confirmed))
    render

    assert_select "section[aria-labelledby=?] turbo-frame[id=?]", heading_id, "comment_composer_#{discussion_key}" do
      assert_select "textarea[data-markdown-editor-compact-value='true']"
      assert_select "input[name='comment[record_id]'][value=?]", discussed_record.id.to_s
    end
  end
end
