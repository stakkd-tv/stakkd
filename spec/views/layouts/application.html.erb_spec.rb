require "rails_helper"

RSpec.describe "layouts/application.html.erb", type: :view do
  before do
    def view.authenticated? = false
    def view.current_user = nil
    render
  end

  it "loads the application stylesheet without the admin stylesheet" do
    assert_select "link[rel=stylesheet][href=?]", view.stylesheet_path("application")
    assert_select "link[rel=stylesheet][href=?]", view.stylesheet_path("admin"), count: 0
  end

  it "renders all dialogs" do
    assert_select "dialog", count: 6
    assert_select "dialog[data-controller=rating-dialog]", count: 1
    assert_select "dialog[data-controller=collection-dialog]", count: 1
    assert_select "dialog[data-controller='history-dialog']"
    assert_select "dialog[data-controller='stack-dialog']"
    assert_select "dialog[data-controller='deletion-dialog']"
    assert_select "dialog[data-controller='edit-stack-dialog']"
  end
end
