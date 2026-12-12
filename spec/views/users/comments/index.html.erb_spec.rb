require "rails_helper"

RSpec.describe "users/comments/index.html.erb", type: :view do
  let(:user) { FactoryBot.create(:user, username: "bob") }
  let(:current_user) { nil }

  before do
    allow(view).to receive(:params).and_return({controller: "users/comments", action: "index"})
    def view.current_user = @current_user
    assign(:current_user, current_user)
    assign(:user, user)
  end

  it "renders the profile owner's heading" do
    render
    assert_select "h1", text: "bob"
    assert_select "h4", text: "bob's comments"
    expect(CGI.unescapeHTML(view.content_for(:title))).to eq("Stakkd - bob's Comments")
  end

  it "renders navigation with only Comments active" do
    render
    assert_select "nav[aria-label='User profile']" do
      assert_select "a[data-active='true']", count: 1
      assert_select "a[data-active='true'][href=?]", user_comments_path(user), text: "Comments"
    end
  end

  context "when viewing your own profile" do
    let(:current_user) { user }

    it "renders the personal heading" do
      render
      assert_select "h4", text: "Your comments"
    end
  end
end
