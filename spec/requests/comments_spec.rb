require "rails_helper"

RSpec.describe "Comments", type: :request do
  let(:record) { FactoryBot.create(:franchise) }
  let(:author) { FactoryBot.create(:user, :confirmed) }
  let(:other_user) { FactoryBot.create(:user, :confirmed) }
  let(:record_params) { {record_type: record.class.polymorphic_name, record_id: record.id} }
  let(:body) { "**New comment**" }

  def sign_in(user)
    allow(Current).to receive(:session).and_return(Session.new(user:))
    allow(Current).to receive(:user).and_return(user)
  end

  def post_comment(parent: nil, user: author)
    record.comments.create!(user:, parent:, body: "Original comment")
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
      it "returns forbidden without changing comments" do
        sign_in(author)
        author.ban!(reason: "Spam")
        expect { submit_request.call }.not_to change { Comment.order(:id).pluck(:id, :body, :deleted_at) }
        expect(response).to have_http_status(:forbidden)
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
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([last.id, first.id])
    end

    it "returns the next page number for top-level comments" do
      comments = Array.new(21) { post_comment }
      get comments_path, params: record_params

      expect(response.parsed_body.fetch("comments").pluck("id")).to eq(comments.last(20).reverse.map(&:id))
      next_page = response.parsed_body.fetch("next_page")
      expect(next_page).to eq(2)

      get comments_path, params: record_params.merge(page: next_page)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([comments.first.id])
      expect(response.parsed_body.fetch("next_page")).to be_nil
    end

    it "returns bad request for an invalid page number" do
      get comments_path, params: record_params.merge(page: "invalid")

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body.fetch("errors")).to eq(["Invalid comment page"])
    end

    it "returns an empty result for a page beyond the end of a discussion" do
      post_comment
      get comments_path, params: record_params.merge(page: 2)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq({"comments" => [], "next_page" => nil})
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
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([first.id, last.id])

      get replies_comment_path(first)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([nested.id])
    end

    it "paginates a nested reply branch independently of its sibling" do
      root = post_comment
      parent = post_comment(parent: root)
      sibling = post_comment(parent: root)
      replies = Array.new(21) { post_comment(parent:) }
      sibling_reply = post_comment(parent: sibling)

      get replies_comment_path(parent)
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq(replies.first(20).map(&:id))
      next_page = response.parsed_body.fetch("next_page")
      expect(next_page).to eq(2)

      get replies_comment_path(sibling), params: {page: next_page}
      expect(response.parsed_body).to eq({"comments" => [], "next_page" => nil})

      get replies_comment_path(sibling)
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([sibling_reply.id])
      expect(response.parsed_body.fetch("next_page")).to be_nil

      get replies_comment_path(parent), params: {page: next_page}
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("comments").pluck("id")).to eq([replies.last.id])
      expect(response.parsed_body.fetch("next_page")).to be_nil
    end

    it "returns not found for a missing parent" do
      get replies_comment_path(0)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /comments" do
    let(:submit_request) { -> { post comments_path, params: {comment: record_params.merge(body:)} } }

    it_behaves_like "a comment write requiring an active user"

    context "with an active account" do
      before { sign_in(author) }

      it "creates a top-level comment using the session author" do
        root = post_comment
        post comments_path(id: root.id), params: {comment: record_params.merge(body:, user_id: other_user.id)}

        expect(response).to have_http_status(:created)
        comment = Comment.find(response.parsed_body.fetch("id"))
        expect(comment).to have_attributes(record_id: record.id, user_id: author.id, body:, parent_id: nil)
      end

      it "returns validation errors for invalid Markdown" do
        post comments_path, params: {comment: record_params.merge(body: " ")}

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.fetch("errors")).to include("Body can't be blank")
        expect(record.comments).to be_empty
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

      it "derives the discussion from its parent and accepts replies at any depth" do
        child = post_comment(parent:, user: other_user)
        post replies_comment_path(child), params: {comment: {body:, parent_id: parent.id}}

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include(
          "parent_id" => child.id, "record_id" => record.id,
          "record_type" => record.class.polymorphic_name, "user_id" => author.id
        )
      end

      it "rejects a conflicting record type" do
        post replies_comment_path(parent), params: {comment: {body:, record_type: "Show"}}

        expect(response).to have_http_status(:unprocessable_content)
        expect(parent.replies).to be_empty
      end

      it "rejects a conflicting record ID" do
        post replies_comment_path(parent), params: {comment: {body:, record_id: record.id + 1}}

        expect(response).to have_http_status(:unprocessable_content)
        expect(parent.replies).to be_empty
      end

      it "rejects a direct reply to a deleted placeholder" do
        existing_reply = post_comment(parent:)
        parent.remove!

        expect { submit_request.call }.not_to change(Comment, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.fetch("errors")).to include("Parent has been deleted")
        expect(Comment.exists?(existing_reply.id)).to be true
      end
    end
  end

  describe "PATCH /comments/:id" do
    let!(:comment) { post_comment }
    let(:submit_request) { -> { patch comment_path(comment), params: {comment: {body:}} } }

    it_behaves_like "a comment write requiring an active user"

    it "allows the author to edit the body of a live reply to a deleted parent" do
      reply = post_comment(parent: comment)
      comment.remove!
      sign_in(author)

      patch comment_path(reply), params: {comment: {body:, parent_id: nil, user_id: other_user.id, record_id: 0}}

      expect(response).to have_http_status(:ok)
      expect(reply.reload).to have_attributes(body:, parent_id: comment.id, user_id: author.id, record_id: record.id)
    end

    it "returns validation errors for an invalid edit" do
      sign_in(author)

      patch comment_path(comment), params: {comment: {body: " "}}

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.fetch("errors")).to include("Body can't be blank")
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

    it "returns not found for another author's comment" do
      sign_in(other_user)

      submit_request.call

      expect(response).to have_http_status(:not_found)
      expect(comment.reload).not_to be_deleted
    end
  end
end
