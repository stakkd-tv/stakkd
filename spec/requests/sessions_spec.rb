require "rails_helper"

RSpec.describe "Session", type: :request do
  describe "GET /session/new" do
    it "returns http success" do
      get new_session_path
      expect(response).to have_http_status(:success)
      assert_select "button i.ph-fill.ph-door-open"
    end
  end

  describe "POST /session" do
    context "when user is found" do
      it "starts a new session for the user" do
        user = FactoryBot.create(:user, :confirmed, email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "123456"}
        expect(user.sessions.count).to eq 1
        expect(cookies[:session_id]).to be_present
      end

      it "redirects with a notice" do
        FactoryBot.create(:user, :confirmed, email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "123456"}
        expect(response).to redirect_to(root_path)
        expect(flash[:notice]).to eq "Successfully logged in. Enjoy your stay!"
      end
    end

    context "when user is found but not confirmed" do
      it "does not sign in any user" do
        user = FactoryBot.create(:user, email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "123456"}
        expect(user.sessions.count).to eq 0
        expect(cookies[:session_id]).not_to be_present
      end

      it "renders 422" do
        FactoryBot.create(:user, email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "1234566"}
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "when user is found but confirmed and banned" do
      it "does not sign in any user" do
        user = FactoryBot.create(:user, :confirmed, banned_at: Time.current, ban_reason: "Test", email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "123456"}
        expect(user.sessions.count).to eq 0
        expect(cookies[:session_id]).not_to be_present
      end

      it "renders 422" do
        FactoryBot.create(:user, :confirmed, banned_at: Time.current, ban_reason: "Test", email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "1234566"}
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "when user is not found" do
      it "does not sign in any user" do
        user = FactoryBot.create(:user, email_address: "user@example.com", password: "123456")
        post session_path, params: {email_address: "user@example.com", password: "1234567"}
        expect(user.sessions.count).to eq 0
        expect(cookies[:session_id]).not_to be_present
      end

      it "renders 422" do
        post session_path, params: {email_address: "user@example.com", password: "1234567"}
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  context "when a signed-in user is banned" do
    before do
      user = FactoryBot.create(:user, :confirmed, password: "123456")
      post session_path, params: {email_address: user.email_address, password: "123456"}
      @session = user.sessions.sole
      user.ban!(reason: "Spam")
    end

    it "ends the session on the next public page request and shows the ban reason" do
      get root_path

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(new_session_path)
      expect(Session.exists?(@session.id)).to be(false)
      expect(cookies[:session_id]).to be_blank

      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Your account has been banned. Reason: Spam")
    end

    it "preserves the ban alert when a Turbo frame redirect reloads the sign-in page" do
      headers = {"Turbo-Frame" => "results", "Accept" => "text/vnd.turbo-stream.html, text/html"}
      delete session_path, headers: headers
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(new_session_path)

      follow_redirect!(headers: headers)
      expect(response.body).to include('<meta name="turbo-visit-control" content="reload">')

      get new_session_path
      expect(response.body).to include("Your account has been banned. Reason: Spam")
    end
  end

  describe "DELETE /session" do
    context "when user is logged in" do
      before do
        @user = FactoryBot.create(:user)
        session = @user.sessions.create!(user_agent: "Mozilla/", ip_address: "192.168.0.1")
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(@user)
      end

      it "terminates the users seassion" do
        delete session_path
        expect(@user.reload.sessions.count).to eq 0
        expect(cookies[:session_id]).not_to be_present
      end

      it "redirects with a notice" do
        delete session_path
        expect(response).to redirect_to(root_path)
        expect(flash[:notice]).to eq "Successfully logged out. Come back soon!"
      end
    end

    context "when user is not logged in" do
      it "redirects to the login page" do
        delete session_path
        expect(response).to redirect_to(new_session_path)
      end
    end
  end
end
