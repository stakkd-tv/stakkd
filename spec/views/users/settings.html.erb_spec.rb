require "rails_helper"

RSpec.describe "users/settings", type: :view do
  before(:each) do
    @user = FactoryBot.create(:user)
    assign(:user, @user)
  end

  it "renders the user settings form" do
    render

    assert_select "header h1", text: "Your Settings"
    assert_select "header i.ph-fill.ph-gear[aria-hidden='true']"
    assert_select "nav[aria-label='Account']" do
      assert_select "a[href=?] i.ph-fill.ph-user", user_path("me")
      assert_select "a[href=?] i.ph-fill.ph-bell", notifications_path
      assert_select "a[href=?] i.ph-fill.ph-gear", user_settings_path
      assert_select "a[aria-current='page']", count: 1
      assert_select "a[aria-current='page'][href=?]", user_settings_path, text: "Settings"
      assert_select "a[href=?]", user_path("me"), text: "Profile"
      assert_select "a[href=?]", notifications_path, text: "Notifications"
    end

    assert_select "form[action='#{user_path(@user)}'][method='post']" do
      assert_select "i.ph-fill.ph-pencil-simple", count: 2
      assert_select "input[name='user[profile_picture]']"
      assert_select "input[name='user[background]']"
      assert_select "textarea[name='user[biography]']"
      assert_select "input[name='user[private]']"
    end
  end
end
