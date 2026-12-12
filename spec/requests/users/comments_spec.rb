require "rails_helper"

module Users
  RSpec.describe "Comments", type: :request do
    describe "GET /users/:username/comments" do
      let(:user) { FactoryBot.create(:user, :confirmed) }

      it "links to the comments tab and marks it active for a signed-out visitor" do
        get user_path(user)
        assert_select "nav[aria-label='User profile'] a[href=?][data-active=false]", user_comments_path(user), text: "Comments"

        get user_comments_path(user)
        expect(response).to have_http_status(:ok)
        assert_select "nav[aria-label='User profile'] a[href=?][data-active=true]", user_comments_path(user), text: "Comments"
        assert_select "h4", text: "#{user.username}'s comments"
      end

      it "lists surviving top-level comments by the profile owner across record discussions" do
        franchise = FactoryBot.create(:franchise)
        movie = FactoryBot.create(:movie)
        other_user = FactoryBot.create(:user)
        older = franchise.comments.create!(user:, body: "An older comment", created_at: 2.days.ago)
        newer = movie.comments.create!(user:, body: "A newer comment", created_at: 1.day.ago)
        reply = franchise.comments.create!(user:, parent: older, body: "A reply")
        franchise.comments.create!(user:, parent: reply, body: "A nested reply")
        movie.comments.create!(user: other_user, body: "Another author's comment")
        deleted = movie.comments.create!(user:, body: "A deleted comment")
        movie.comments.create!(user: other_user, parent: deleted, body: "Keeps the deleted placeholder")
        deleted.remove!
        older.update!(body: "An edited older comment")

        get user_comments_path(user)

        assert_select "article[id^='comment_']", count: 2 do |entries|
          expect(entries.map { |entry| entry["id"] }).to eq(["comment_#{newer.id}", "comment_#{older.id}"])
        end
      end

      it "limits the first batch to 20 comments and breaks timestamp ties by ID" do
        record = FactoryBot.create(:franchise)
        timestamp = 1.day.ago
        comments = Array.new(21) { record.comments.create!(user:, body: "A comment", created_at: timestamp) }

        get user_comments_path(user)

        assert_select "article[id^='comment_']", count: 20 do |entries|
          expect(entries.map { |entry| entry["id"] }).to eq(comments.last(20).reverse.map { |comment| "comment_#{comment.id}" })
        end
      end

      it "loads the second page in order when comments share a timestamp" do
        stub_const("Comment::PER_PAGE", 2)
        record = FactoryBot.create(:franchise)
        timestamp = Time.current.change(usec: 123456)
        oldest, older, boundary, newest = Array.new(4) { record.comments.create!(user:, body: "A comment", created_at: timestamp) }

        get user_comments_path(user)
        assert_select "#profile_comments article", count: 2 do |entries|
          expect(entries.map { |entry| entry["id"] }).to eq(["comment_#{newest.id}", "comment_#{boundary.id}"])
        end
        next_path = Nokogiri::HTML(response.body).at_css("#load_more_profile_comments")["src"]
        expect(next_path).to eq(user_comments_path(user, page: 2, format: :turbo_stream))

        get next_path

        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        assert_select "turbo-stream[action='append'][target='profile_comments'] article", count: 2 do |entries|
          expect(entries.map { |entry| entry["id"] }).to eq(["comment_#{older.id}", "comment_#{oldest.id}"])
        end
        assert_select "turbo-stream[action='remove'][target='load_more_profile_comments']"
      end

      context "when the profile is private" do
        let!(:comment) { FactoryBot.create(:franchise).comments.create!(user:, body: "A private profile owner's comment") }

        before { user.update!(private: true) }

        it "redirects a signed-out visitor to the private profile" do
          get user_comments_path(user)
          expect(response).to redirect_to(user_path(user))

          follow_redirect!
          assert_select "nav[aria-label='User profile']", count: 0
          assert_select "article#comment_#{comment.id}", count: 0
        end

        it "redirects a signed-in visitor to the private profile" do
          visitor = FactoryBot.create(:user, :confirmed)
          post session_path, params: {email_address: visitor.email_address, password: visitor.password}
          expect(response).to redirect_to(root_url)

          get user_comments_path(user)
          expect(response).to redirect_to(user_path(user))
        end

        it "redirects a subsequent batch request after the profile becomes private" do
          stub_const("Comment::PER_PAGE", 1)
          comment.record.comments.create!(user:, body: "One more comment")
          user.update!(private: false)
          get user_comments_path(user)
          next_path = Nokogiri::HTML(response.body).at_css("#load_more_profile_comments")["src"]
          user.update!(private: true)

          get next_path

          expect(response).to redirect_to(user_path(user))
          expect(response.body).not_to include(comment.body)
        end

        it "allows the profile owner to open their comments tab" do
          post session_path, params: {email_address: user.email_address, password: user.password}

          get user_comments_path(user)
          expect(response).to have_http_status(:ok)
          assert_select "nav[aria-label='User profile'] a[href=?][data-active=true]", user_comments_path(user), text: "Comments"
          assert_select "h4", text: "Your comments"
          assert_select "article#comment_#{comment.id} [data-markdown-renderer-markdown-value=?]", comment.body
        end
      end
    end
  end
end
