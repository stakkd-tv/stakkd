require "rails_helper"

module Admin
  RSpec.feature "Administration layout", type: :system, js: true do
    before do
      sign_in(FactoryBot.create(:user, :confirmed, :all_access))
      # TODO: Temporary. Remove when FontAwesome is no longer used.
      assert_no_console_errors(page, CSS + ["https://kit.fontawesome.com/"])
      visit admin_root_path
    end

    scenario "Collapsing and restoring the desktop sidebar" do
      expect(page).to have_css("nav a[aria-current='page']", text: "Dashboard")
      expect(page).to have_css("nav[aria-label='Breadcrumb'] [aria-current='page']", text: "Dashboard")
      find("button[aria-label='Toggle sidebar']").click
      expect(page).to have_css("button[aria-controls='admin-sidebar'][aria-expanded='false']")
      expect(page).to have_link("Dashboard", href: admin_root_path)
      expect(page).to have_link("Back to Stakkd", href: root_path)

      refresh
      expect(page).to have_css("button[aria-controls='admin-sidebar'][aria-expanded='false']")
      find("button[aria-label='Toggle sidebar']").click
      expect(page).to have_css("button[aria-controls='admin-sidebar'][aria-expanded='true']")
    end

    scenario "Choosing a theme and keeping it across page loads" do
      find("button[aria-label='Dark mode']").click
      expect(page).to have_css("body", style: {"color-scheme" => "dark"})
      refresh
      expect(page).to have_css("button[value='dark'][aria-pressed='true']")

      find("button[aria-label='Light mode']").click
      expect(page).to have_css("body", style: {"color-scheme" => "light"})
      expect(page).to have_css("button[value='light'][aria-pressed='true']")
      refresh
      expect(page).to have_css("body", style: {"color-scheme" => "light"})
      expect(page).to have_css("button[value='light'][aria-pressed='true']")
    end
  end
end
