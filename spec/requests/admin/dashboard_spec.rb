require "rails_helper"

module Admin
  RSpec.describe "Dashboard", type: :request do
    describe "GET /admin" do
      let(:user) { FactoryBot.create(:user, :confirmed) }

      def sign_in(user)
        post session_path, params: {email_address: user.email_address, password: user.password}
      end

      it "redirects guests to sign in and returns admins to the dashboard" do
        admin = FactoryBot.create(:user, :confirmed, :all_access)
        get admin_root_path
        expect(response).to redirect_to(new_session_path)

        sign_in(admin)
        expect(response).to redirect_to(admin_root_path)
        follow_redirect!
        expect(response).to have_http_status(:ok)
      end

      it "forbids regular users" do
        sign_in(user)
        get admin_root_path
        expect(response).to have_http_status(:forbidden)
      end

      it "forbids unconfirmed admins" do
        user.promote_to_admin!
        sign_in(user)
        user.update!(confirmed_at: nil)

        get admin_root_path
        expect(response).to have_http_status(:forbidden)
      end

      it "signs out banned admins" do
        user.promote_to_admin!
        sign_in(user)
        user.ban!(reason: "Spam")

        expect { get admin_root_path }.to change { user.sessions.count }.from(1).to(0)
        expect(response).to redirect_to(new_session_path)
        expect(response).to have_http_status(:see_other)
      end

      it "allows admins with permissions" do
        user.promote_to_admin!(permissions: [:manage_reports])
        sign_in(user)

        get admin_root_path
        expect(response).to have_http_status(:ok)
      end

      it "allows admins without permissions and denies access immediately after demotion" do
        user.promote_to_admin!
        sign_in(user)
        get admin_root_path
        expect(response).to have_http_status(:ok)

        user.demote_from_admin!
        get admin_root_path
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
