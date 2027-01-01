require "rails_helper"

RSpec.describe "Comments", type: :request do
  let(:record) { FactoryBot.create(:franchise) }
  let(:author) { FactoryBot.create(:user, :confirmed) }
  let(:other_user) { FactoryBot.create(:user, :confirmed) }
  let(:record_params) { {record_type: record.class.polymorphic_name, record_id: record.id} }
  let(:body) { "**New comment**" }

  let(:composer_id) { "comment_composer_franchise_#{record.id}" }
  let(:oversized_body) { "Draft " + "a" * 10_000 }

  def sign_in(user)
    allow(Current).to receive(:session).and_return(Session.new(user:))
    allow(Current).to receive(:user).and_return(user)
  end

  def post_comment(parent: nil, user: author, body: "Original comment")
    record.comments.create!(user:, parent:, body:)
  end

  def frame_headers(id)
    {"Turbo-Frame" => id, "Accept" => "text/vnd.turbo-stream.html, text/html"}
  end

  def assert_draft(frame_id, body, field_error: true)
    expect(response).to have_http_status(:unprocessable_content)
    assert_select "turbo-frame[id=?]", frame_id do
      assert_select "textarea[data-markdown-editor-compact-value='true'][aria-invalid='true']", text: body
      if field_error
        assert_select "textarea[data-field-error='true'] + small"
        assert_select "[role=alert]", count: 0
      else
        assert_select "textarea[aria-describedby=?]", "#{frame_id}_errors"
        assert_select "[role=alert][id=?]", "#{frame_id}_errors"
      end
    end
  end

  def rendered_comment_ids
    Nokogiri::HTML.fragment(response.body).css("article[id^='comment_']").map { |node| node["id"].delete_prefix("comment_").to_i }
  end

  shared_examples "a comment write requiring an active user" do
    context "when signed out" do
      it "returns unauthorized without changing comments" do
        expect { submit_request.call }.not_to change { Comment.order(:id).pluck(:id, :body, :deleted_at) }
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with an unconfirmed account" do
      it "returns forbidden without changing comments" do
        sign_in(FactoryBot.create(:user))
        expect { submit_request.call }.not_to change { Comment.order(:id).pluck(:id, :body, :deleted_at) }
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "with a session for a subsequently banned account" do
      it "ends the session and redirects to sign-in without changing comments" do
        post session_path, params: {email_address: author.email_address, password: author.password}
        session = author.sessions.sole
        author.ban!(reason: "Spam")

        expect { submit_request.call }.not_to change { Comment.order(:id).pluck(:id, :body, :deleted_at) }
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(new_session_path)
        expect(Session.exists?(session.id)).to be(false)
        expect(cookies[:session_id]).to be_blank
      end
    end
  end

  describe "GET /comments" do
    it "publicly lists only the selected record's top-level comments, newest first" do
      first = post_comment
      last = post_comment
      post_comment(parent: first)
      FactoryBot.create(:franchise).comments.create!(user: author, body: "Another discussion")

      get comments_path, params: record_params

      expect(response).to have_http_status(:ok)
      expect(rendered_comment_ids).to eq([last.id, first.id])
    end

    it "passes live Markdown to the renderer and displays deleted comments as placeholders" do
      source = "**Great movie** <img src='poster.png'>"
      live_comment = post_comment(body: source)
      deleted_comment = post_comment
      post_comment(parent: deleted_comment)
      deleted_comment.remove!

      get comments_path, params: record_params

      assert_select "article#comment_#{live_comment.id}" do
        assert_select ".rendered-markdown[data-controller='markdown-renderer'][data-markdown-renderer-markdown-value=?]", source do
          assert_select "img", count: 0
        end
      end
      assert_select "article#comment_#{deleted_comment.id}" do
        assert_select "p", text: "Comment deleted"
        assert_select "[data-controller='markdown-renderer']", count: 0
      end
    end

    it "appends more comments and replaces or removes the load button" do
      comments = Array.new(41) { post_comment }
      list_id = "comments_franchise_#{record.id}"
      load_more_id = "load_more_#{list_id}"
      second_path = comments_path(**record_params, page: 2)
      third_path = comments_path(**record_params, page: 3)

      get comments_path, params: record_params

      expect(rendered_comment_ids).to eq(comments.last(20).reverse.map(&:id))
      assert_select "turbo-frame[id=?] + turbo-frame[id=?] a[href=?][data-turbo-stream='true']",
        list_id, load_more_id, second_path, text: "Load more"

      get second_path, headers: frame_headers(load_more_id)

      expect(response.media_type).to eq(Mime[:turbo_stream].to_s)
      expect(rendered_comment_ids).to eq(comments[1, 20].reverse.map(&:id))
      assert_select "turbo-stream[action=append][target=?]", list_id
      assert_select "turbo-stream[action=replace][target=?] a[href=?]", load_more_id, third_path

      get third_path, headers: frame_headers(load_more_id)

      expect(rendered_comment_ids).to eq([comments.first.id])
      assert_select "turbo-stream[action=append][target=?]", list_id
      assert_select "turbo-stream[action=remove][target=?]", load_more_id
    end

    it "returns bad request for an invalid page number" do
      get comments_path, params: record_params.merge(page: "invalid")

      expect(response).to have_http_status(:bad_request)
    end

    it "returns an empty result for a page beyond the end of a discussion" do
      post_comment
      get comments_path, params: record_params.merge(page: 2)

      expect(response).to have_http_status(:ok)
      expect(rendered_comment_ids).to be_empty
    end

    it "rejects an unsupported record type" do
      get comments_path, params: {record_type: "User", record_id: author.id}

      expect(response).to have_http_status(:not_found)
    end

    it "rejects a malformed record ID" do
      get comments_path, params: record_params.merge(record_id: "#{record.id}-invalid")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /comments/:id/replies" do
    it "publicly lists only direct replies, oldest first, under a deleted parent" do
      root = post_comment
      first = post_comment(parent: root)
      last = post_comment(parent: root)
      nested = post_comment(parent: first)
      root.remove!

      get replies_comment_path(root)

      expect(response).to have_http_status(:ok)
      expect(rendered_comment_ids).to eq([first.id, last.id])

      get replies_comment_path(first)

      expect(response).to have_http_status(:ok)
      expect(rendered_comment_ids).to eq([nested.id])
    end

    it "shows deleted attribution and only offers actions the active viewer can use" do
      former_author = FactoryBot.create(:user, :confirmed)
      root = post_comment(user: former_author)
      own_reply = post_comment(parent: root)
      other_reply = post_comment(parent: root, user: other_user)
      removed_reply = post_comment(parent: root)
      post_comment(parent: removed_reply, user: other_user)
      removed_reply.remove!
      former_author.destroy!
      sign_in(author)

      get comments_path, params: record_params

      assert_select "article#comment_#{root.id}" do
        assert_select "span", text: "deleted user"
        assert_select "img.comment-avatar[src*='user']"
      end

      get replies_comment_path(root)

      assert_select "article#comment_#{own_reply.id}" do
        assert_select "p", text: "Replied to deleted user"
        assert_select "a", text: "Reply"
        assert_select "a", text: "Edit"
        assert_select "button", text: "Delete"
        assert_select "a", text: "Load replies", count: 0
      end
      assert_select "article#comment_#{other_reply.id}" do
        assert_select "a", text: "Reply"
        assert_select "a", text: "Edit", count: 0
        assert_select "button", text: "Delete", count: 0
      end
      assert_select "article#comment_#{removed_reply.id}" do
        assert_select "p", text: "Comment deleted"
        assert_select "a", text: "Load replies"
        assert_select "a", text: "Reply", count: 0
        assert_select "a", text: "Edit", count: 0
        assert_select "button", text: "Delete", count: 0
      end
    end

    it "paginates a nested reply branch independently of its sibling" do
      root = post_comment
      parent = post_comment(parent: root)
      sibling = post_comment(parent: root)
      replies = Array.new(21) { post_comment(parent:) }
      sibling_reply = post_comment(parent: sibling)

      get replies_comment_path(parent)
      expect(rendered_comment_ids).to eq(replies.first(20).map(&:id))
      next_path = replies_comment_path(parent, page: 2)
      list_id = "replies_comment_#{parent.id}"
      load_more_id = "load_more_#{list_id}"
      assert_select "turbo-frame[id=?] a[href=?][data-turbo-stream='true']", load_more_id, next_path, text: "Load more"

      get replies_comment_path(sibling), params: {page: 2}
      expect(rendered_comment_ids).to be_empty

      get replies_comment_path(sibling)
      expect(rendered_comment_ids).to eq([sibling_reply.id])
      assert_select "a", text: "Load more", count: 0

      get next_path, headers: frame_headers(load_more_id)

      expect(response).to have_http_status(:ok)
      expect(rendered_comment_ids).to eq([replies.last.id])
      assert_select "turbo-stream[action=append][target=?]", list_id
      assert_select "turbo-stream[action=remove][target=?]", load_more_id
      assert_select "turbo-stream[target=?]", "replies_comment_#{sibling.id}", count: 0
    end

    it "returns not found for a missing parent" do
      get replies_comment_path(0)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /comments/new" do
    it "shows a sign-in prompt in place of the editor for guests" do
      get new_comment_path, params: record_params

      expect(response).to have_http_status(:ok)
      assert_select "turbo-frame[id=?]", composer_id do
        assert_select "a[href=?][data-turbo-frame='_top']", new_session_path, text: "Log in"
        assert_select "textarea", count: 0
      end
    end

    it "shows the compact editor and record fields for active accounts" do
      sign_in(author)
      get new_comment_path, params: record_params

      assert_select "turbo-frame[id=?]", composer_id do
        assert_select "form[action=?]", comments_path
        assert_select "textarea[data-controller='markdown-editor'][data-markdown-editor-compact-value='true'][aria-label='Write a comment'][maxlength='10000']"
        assert_select "input[type=submit][value='Post comment']"
        assert_select "a", text: "Cancel", count: 0
        assert_select "input[name='comment[record_type]'][value='Franchise']"
        assert_select "input[name='comment[record_id]'][value=?]", record.id.to_s
      end
    end

    it "shows the same sign-in prompt for an unconfirmed account" do
      sign_in(FactoryBot.create(:user))
      get new_comment_path, params: record_params

      assert_select "turbo-frame[id=?]", composer_id do
        assert_select "a[href=?][data-turbo-frame='_top']", new_session_path, text: "Log in"
        assert_select "textarea", count: 0
      end
    end
  end

  describe "GET /comments/:id/reply" do
    let(:parent) { post_comment }
    let(:reply_id) { "reply_comment_#{parent.id}" }

    it "loads a reply editor in its own frame" do
      sign_in(other_user)
      get reply_comment_path(parent), headers: frame_headers(reply_id)

      assert_select "turbo-frame[id=?]", reply_id do
        assert_select "form[action=?]", replies_comment_path(parent)
        assert_select "textarea[aria-label='Write a reply']"
        assert_select "a[href=?]", reply_comment_path(parent, cancel: "1"), text: "Cancel"
      end
    end

    it "empties the reply frame on cancellation" do
      sign_in(other_user)
      get reply_comment_path(parent, cancel: "1"), headers: frame_headers(reply_id)

      assert_select "turbo-frame[id=?]", reply_id do
        assert_select "form", count: 0
      end
    end

    it "returns unauthorized for guests" do
      get reply_comment_path(parent), headers: frame_headers(reply_id)

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns not found for a deleted placeholder" do
      record.comments.create!(user: other_user, parent:, body: "Existing reply")
      parent.remove!
      sign_in(other_user)

      get reply_comment_path(parent), headers: frame_headers(reply_id)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /comments/:id/edit" do
    let(:parent) { post_comment }
    let(:edit_id) { "edit_comment_#{parent.id}" }

    it "loads the author's Markdown in the edit frame" do
      sign_in(author)
      get edit_comment_path(parent), headers: frame_headers(edit_id)

      assert_select "turbo-frame[id=?]", edit_id do
        assert_select "form[action=?]", comment_path(parent)
        assert_select "input[name='_method'][value='patch']"
        assert_select "textarea[aria-label='Edit comment']", text: "Original comment"
        assert_select "input[name='comment[record_id]']", count: 0
        assert_select "input[type=submit][value='Save changes']"
        assert_select "a[href=?]", edit_comment_path(parent, cancel: "1"), text: "Cancel"
      end
    end

    it "empties the edit frame on cancellation" do
      sign_in(author)
      get edit_comment_path(parent, cancel: "1"), headers: frame_headers(edit_id)

      assert_select "turbo-frame[id=?]", edit_id do
        assert_select "form", count: 0
      end
    end

    it "returns not found to anyone other than the author" do
      sign_in(other_user)
      get edit_comment_path(parent), headers: frame_headers(edit_id)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /comments" do
    let(:submit_request) { -> { post comments_path, params: {comment: record_params.merge(body:)} } }

    it_behaves_like "a comment write requiring an active user"

    context "with an active account" do
      before { sign_in(author) }

      it "notifies an existing account mentioned in a new comment" do
        body = "@#{other_user.username} @#{other_user.username.upcase}"
        post comments_path, params: {comment: record_params.merge(body:)}

        expect(other_user.notifications.sole).to have_attributes(source: Comment.find_by!(body:), kind: "mention")
      end

      it "creates a top-level comment using the session author" do
        root = post_comment
        post comments_path(id: root.id), params: {comment: record_params.merge(body:, user_id: other_user.id)}, headers: frame_headers(composer_id)

        expect(response.media_type).to eq(Mime[:turbo_stream].to_s)
        comment = Comment.find_by!(body:)
        assert_select "turbo-stream[action=prepend][target=?] article#comment_#{comment.id}", "comments_franchise_#{record.id}"
        assert_select "turbo-stream[action=replace][target=?] textarea", composer_id, text: ""

        expect(comment).to have_attributes(record_id: record.id, user_id: author.id, body:, parent_id: nil)
      end

      it "keeps an invalid Markdown draft and displays the error beside the editor" do
        post comments_path, params: {comment: record_params.merge(body: oversized_body)}, headers: frame_headers(composer_id)

        assert_draft(composer_id, oversized_body)
        expect(Comment.where(record:)).to be_empty
      end

      it "does not create a notification when the comment fails to save" do
        body = "@#{other_user.username} #{oversized_body}"

        expect do
          post comments_path, params: {comment: record_params.merge(body:)}, headers: frame_headers(composer_id)
        end.not_to change(Notification, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns not found for a missing catalogue record" do
        post comments_path, params: {comment: record_params.merge(body:, record_id: record.id + 1)}

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "POST /comments/:id/replies" do
    let!(:parent) { post_comment(user: other_user) }
    let(:submit_request) { -> { post replies_comment_path(parent), params: {comment: {body:}} } }

    it_behaves_like "a comment write requiring an active user"

    context "with an active account" do
      before { sign_in(author) }

      it "notifies the parent author once and other mentioned users separately" do
        mentioned = FactoryBot.create(:user)
        body = "@#{other_user.username} @#{mentioned.username} @#{author.username}"
        post replies_comment_path(parent), params: {comment: {body:}}

        reply = Comment.find_by!(body:)
        expect(Notification.where(source: reply).pluck(:recipient_id, :kind)).to contain_exactly(
          [other_user.id, "reply"], [mentioned.id, "mention"]
        )
      end

      it "uses the parent in the URL to place a nested reply in the right discussion" do
        child = post_comment(parent:, user: other_user)
        post replies_comment_path(child), params: {
          comment: {body:, parent_id: parent.id, record_type: "Movie", record_id: record.id + 1}
        }, headers: frame_headers("reply_comment_#{child.id}")

        expect(response.media_type).to eq(Mime[:turbo_stream].to_s)
        reply = Comment.find_by!(body:)
        assert_select "turbo-stream[action=append] article#comment_#{reply.id}"
        assert_select "turbo-stream[action=update][target=?]", "reply_comment_#{child.id}"
        assert_select "turbo-stream[action=replace][target=?] turbo-frame[id=?] article#comment_#{reply.id}",
          "load_replies_comment_#{child.id}", "replies_comment_#{child.id}"
        expect(reply).to have_attributes(
          parent_id: child.id, record_id: record.id, record_type: "Franchise", user_id: author.id
        )
      end

      it "displays the body and parent validation errors once each" do
        post_comment(parent:)
        parent.remove!

        post replies_comment_path(parent), params: {comment: {body: " "}}, headers: frame_headers("reply_comment_#{parent.id}")

        expect(response).to have_http_status(:unprocessable_content)
        assert_select "textarea[aria-invalid='true'][aria-describedby=?]", "reply_comment_#{parent.id}_errors"
        assert_select "small", text: "Body can't be blank", count: 1
        assert_select "[role=alert] li", text: "Parent has been deleted", count: 1
        assert_select "[role=alert] li", count: 1
      end

      it "rejects a direct reply to a deleted placeholder" do
        existing_reply = post_comment(parent:)
        parent.remove!

        expect { submit_request.call }.not_to change(Comment, :count)

        expect(response).to have_http_status(:unprocessable_content)
        assert_draft("reply_comment_#{parent.id}", body, field_error: false)
        assert_select "[role=alert]", text: "Parent has been deleted"
        expect(Comment.exists?(existing_reply.id)).to be true
      end
    end
  end

  describe "PATCH /comments/:id" do
    let!(:comment) { post_comment }
    let(:submit_request) { -> { patch comment_path(comment), params: {comment: {body:}} } }

    it_behaves_like "a comment write requiring an active user"

    it "notifies a newly mentioned user once across edits" do
      sign_in(author)
      mention = "@#{other_user.username}"
      patch comment_path(comment), params: {comment: {body: mention}}
      expect(other_user.notifications.sole).to have_attributes(source: comment, actor: author, kind: "mention")

      patch comment_path(comment), params: {comment: {body: "Removed mention"}}
      other_user.notifications.delete_all
      expect do
        patch comment_path(comment), params: {comment: {body: "Hello #{mention}"}}
      end.not_to change(Notification, :count)
    end

    it "renders the updated body in the edit frame for an HTML response" do
      sign_in(author)
      frame_id = "edit_comment_#{comment.id}"
      patch comment_path(comment), params: {comment: {body:}}, headers: {"Turbo-Frame" => frame_id, "Accept" => "text/html"}

      expect(response).to have_http_status(:ok)
      assert_select "turbo-frame[id=?] [data-markdown-renderer-markdown-value=?]", frame_id, body
      expect(comment.reload.body).to eq(body)
    end

    it "allows the author to edit the body of a live reply to a deleted parent" do
      reply = post_comment(parent: comment)
      comment.remove!
      sign_in(author)

      frame_id = "edit_comment_#{reply.id}"
      patch comment_path(reply), params: {comment: {body:, parent_id: nil, user_id: other_user.id, record_id: 0}},
        headers: frame_headers(frame_id)

      expect(response.media_type).to eq(Mime[:turbo_stream].to_s)
      assert_select "turbo-stream[action=replace][target=?] [data-markdown-renderer-markdown-value=?]", "content_comment_#{reply.id}", body
      assert_select "turbo-stream[action=update][target=?]", frame_id
      expect(reply.reload).to have_attributes(body:, parent_id: comment.id, user_id: author.id, record_id: record.id)
    end

    it "returns validation errors for an invalid edit" do
      sign_in(author)

      frame_id = "edit_comment_#{comment.id}"
      patch comment_path(comment), params: {comment: {body: oversized_body}}, headers: frame_headers(frame_id)

      assert_draft(frame_id, oversized_body)
      expect(comment.reload.body).to eq("Original comment")
    end

    it "returns not found for another author's comment" do
      sign_in(other_user)

      submit_request.call

      expect(response).to have_http_status(:not_found)
      expect(comment.reload.body).to eq("Original comment")
    end

    it "returns not found for the author's deleted placeholder" do
      post_comment(parent: comment)
      comment.remove!
      sign_in(author)

      submit_request.call

      expect(response).to have_http_status(:not_found)
      expect(comment.reload.body).to be_nil
    end
  end

  describe "DELETE /comments/:id" do
    let!(:comment) { post_comment }
    let(:submit_request) { -> { delete comment_path(comment) } }

    it_behaves_like "a comment write requiring an active user"

    it "lets the author remove a comment and preserves its replies" do
      reply = post_comment(parent: comment, user: other_user)
      sign_in(author)

      submit_request.call

      expect(response).to have_http_status(:no_content)
      expect(comment.reload).to have_attributes(body: nil, deleted?: true)
      expect(reply.reload.parent_id).to eq(comment.id)
    end

    it "resolves reports on a placeholder until its last reply is removed" do
      reply = post_comment(parent: comment)
      report = FactoryBot.create(:report, reportable: comment, reporter: other_user)
      sign_in(author)

      submit_request.call
      expect(report.reload).to have_attributes(status: "resolved", automatically_resolved: true)

      delete comment_path(reply)
      expect(Report.exists?(report.id)).to be false
    end

    it "updates only the comment content when leaving a placeholder" do
      post_comment(parent: comment, user: other_user)
      sign_in(author)

      delete comment_path(comment), headers: frame_headers("content_comment_#{comment.id}")

      expect(response.media_type).to eq(Mime[:turbo_stream].to_s)
      assert_select "turbo-stream[action=replace][target=?] p", "content_comment_#{comment.id}", text: "Comment deleted"
      assert_select "turbo-stream[target=?]", "reply_branch_comment_#{comment.id}", count: 0
    end

    it "removes a deleted leaf and its pruned placeholder ancestors" do
      root = post_comment
      leaf = post_comment(parent: root)
      root.remove!
      sign_in(author)

      delete comment_path(leaf), headers: frame_headers("content_comment_#{leaf.id}")

      assert_select "turbo-stream[action=remove][target=?]", "comment_#{leaf.id}"
      assert_select "turbo-stream[action=remove][target=?]", "comment_#{root.id}"
    end

    it "clears reply loading controls when the last reply to a live parent is removed" do
      leaf = post_comment(parent: comment)
      sign_in(author)

      delete comment_path(leaf), headers: frame_headers("content_comment_#{leaf.id}")

      assert_select "turbo-stream[action=replace][target=?]", "load_replies_comment_#{comment.id}" do
        assert_select "a", count: 0
      end
      assert_select "turbo-stream[action=remove][target=?]", "load_more_replies_comment_#{comment.id}"
    end

    it "returns not found for another author's comment" do
      sign_in(other_user)

      submit_request.call

      expect(response).to have_http_status(:not_found)
      expect(comment.reload).not_to be_deleted
    end
  end
end
