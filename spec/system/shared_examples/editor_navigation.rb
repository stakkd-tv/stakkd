RSpec.shared_examples "editor navigation" do |type, last_section, previous_section, overflowing: true|
  scenario "navigating header tabs on mobile and using Turbo Back and Forward" do
    record = FactoryBot.create(type)
    page.current_window.resize_to(320, 844)
    visit public_send("edit_#{record.route_name}_path", record.records_for_polymorphic_paths)

    within "header nav[aria-label='Editor navigation']" do
      expect(page).to have_css "a[aria-current='page']", text: "Details"
      if overflowing
        expect(page).to have_css "button[data-header-nav-target=previous][disabled]"
        find("button[data-header-nav-target=next]").click
        expect(page).to have_css "button[data-header-nav-target=previous]:not([disabled])"
      else
        expect(page).not_to have_css "button[data-header-nav-target=previous]"
        expect(page).not_to have_css "button[data-header-nav-target=next]"
      end
    end

    last_path = within("header nav[aria-label='Editor navigation']") do
      find_link(last_section, exact: true, visible: :all)[:href]
    end
    # Opening a later section must reveal its active tab automatically.
    visit last_path
    previous_path = within "header nav[aria-label='Editor navigation']" do
      expect(page).to have_css "a[aria-current='page']", text: last_section
      expect(page).to have_css "button[data-header-nav-target=next][disabled]" if overflowing
      path = find_link(previous_section, exact: true)[:href]
      click_link previous_section, exact: true
      path
    end
    expect(page).to have_current_path(previous_path)
    expect(page).to have_css "header nav a[aria-current='page']", text: previous_section

    page.go_back
    expect(page).to have_current_path(last_path)
    expect(page).to have_css "header nav a[aria-current='page']", text: last_section
    page.go_forward
    expect(page).to have_current_path(previous_path)
    expect(page).to have_css "header nav a[aria-current='page']", text: previous_section

    page.current_window.resize_to(1920, 1080)
    within "header nav[aria-label='Editor navigation']" do
      expect(page).not_to have_css "button[data-header-nav-target=previous]"
      expect(page).not_to have_css "button[data-header-nav-target=next]"
    end
  end
end
