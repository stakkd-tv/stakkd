require "rails_helper"

RSpec.describe "layouts/admin/application.html.erb", type: :view do
  let(:user) { FactoryBot.build(:user) }

  before do
    def view.current_user = @current_user
    assign(:current_user, user)
    render
  end

  it "loads the application and admin stylesheets" do
    assert_select "link[rel=stylesheet][href=?]", view.stylesheet_path("application")
    assert_select "link[rel=stylesheet][href=?]", view.stylesheet_path("admin")
  end

  it "links to the admin dashboard" do
    assert_select "nav a[href=?]", admin_root_path, text: "Dashboard"
  end

  it "links back to the main site" do
    assert_select "aside a[href=?]", root_path, text: "Back to Stakkd"
  end

  it "shows the signed-in administrator's avatar and username" do
    assert_select "aside img[src=?]", view.image_path(user.avatar)
    assert_select "aside p", text: user.username
  end
end
