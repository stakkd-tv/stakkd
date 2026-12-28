require "rails_helper"

RSpec.describe "Pages", type: :request do
  describe "GET /" do
    it "returns http success" do
      get root_path
      expect(response).to have_http_status(:success)
      assert_select "a[href=?] i.ph-fill.ph-question", about_path
      assert_select "[data-nav-target=searchWrapper] i.ph-fill.ph-magnifying-glass"
      assert_select "a[href=?] i.ph-fill.ph-users-three", contribute_path
      assert_select "i.ph-fill.ph-git-branch"
      assert_select "i.ph-fill.ph-chats"
      assert_select "i.ph-fill.ph-hand-fist"
      assert_select "i.ph-fill.ph-lock"
      assert_select "i.ph-fill.ph-puzzle-piece"
      assert_select "a[href=?] i.ph.ph-signature", new_user_path, count: 3
      assert_select "table i.ph-fill.ph-check-square[aria-label=Yes]", count: 9
      assert_select "table i.ph-fill.ph-x-square[aria-label=No]", count: 9
      assert_select "a#login-link i.ph-fill.ph-sign-in"
      assert_select "footer i.ph-fill.ph-heart"
      assert_select "a[href=?] i.si.si-github", "https://github.com/stakkd-tv"
      assert_select "a[href=?] i.si.si-discord", "https://discord.com"
      assert_select "link[rel='stylesheet'][href*='simple-icons-font@']"
      assert_select "script[src*='kit.fontawesome.com']", count: 0
    end

    it "shows the navigation icons in both signed-in menus" do
      user = FactoryBot.create(:user, :confirmed)
      allow(Current).to receive(:session).and_return(Session.new(user:))
      allow(Current).to receive(:user).and_return(user)

      get root_path
      assert_select "a[href=?] i.ph-fill.ph-globe-hemisphere-east", countries_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-user", user_path("me"), count: 2
      assert_select "a[href=?] i.ph-fill.ph-video-camera", movies_path, count: 2
      assert_select "button#close-sidebar[aria-label='Close sidebar'] i.ph-fill.ph-x"
      assert_select "a[href=?] i.ph-fill.ph-television", shows_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-toolbox", franchises_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-play", user_history_index_path("me"), count: 2
      assert_select "a[href=?] i.ph-fill.ph-sign-out", session_path, count: 2
      assert_select "[data-controller=nav] i.ph-fill.ph-plus, #sidebar summary i.ph-fill.ph-plus", count: 2
      assert_select "a[href=?] i.ph-fill.ph-mask-happy", genres_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-person", people_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-translate", languages_path, count: 2
      assert_select "a[href=?] i.ph-fill.ph-stack", user_stacks_path("me"), count: 2
      assert_select "a[href=?] i.ph-fill.ph-list-checks", watchlist_user_path("me"), count: 2
      assert_select "a[href=?] i.ph-fill.ph-gear", user_settings_path, count: 2
    end
  end

  describe "GET /stacks" do
    it "returns http success" do
      get stacks_path
      expect(response).to have_http_status(:success)
      assert_select "i.ph-fill.ph-sort-descending"
      assert_select "i.ph-fill.ph-link"
      assert_select "details[data-controller=faq-disclosure] summary i.ph-fill.ph-caret-down"
    end
  end
end
