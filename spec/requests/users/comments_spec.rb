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

      context "when the profile is private" do
        before { user.update!(private: true) }

        it "redirects a signed-out visitor to the private profile" do
          get user_comments_path(user)
          expect(response).to redirect_to(user_path(user))

          follow_redirect!
          assert_select "nav[aria-label='User profile']", count: 0
        end

        it "redirects a signed-in visitor to the private profile" do
          visitor = FactoryBot.create(:user, :confirmed)
          post session_path, params: {email_address: visitor.email_address, password: visitor.password}
          expect(response).to redirect_to(root_url)

          get user_comments_path(user)
          expect(response).to redirect_to(user_path(user))
        end

        it "allows the profile owner to open their comments tab" do
          post session_path, params: {email_address: user.email_address, password: user.password}

          get user_comments_path(user)
          expect(response).to have_http_status(:ok)
          assert_select "nav[aria-label='User profile'] a[href=?][data-active=true]", user_comments_path(user), text: "Comments"
          assert_select "h4", text: "Your comments"
        end
      end
    end
  end
end
