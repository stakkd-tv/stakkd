# frozen_string_literal: true

require "rails_helper"

RSpec.feature "Catalog load more changes", type: :system, js: true do
  {
    movie: :overview,
    show: :overview,
    season: :overview,
    episode: :overview,
    person: :biography,
    company: :description,
    franchise: :overview
  }.each do |type, field|
    scenario "Loading more #{type} changes while signed out" do
      record = FactoryBot.create(type)
      per_page = CatalogAudit::Timeline::PER_PAGE

      (per_page * 2).times do |index|
        record.update!(field => "Catalog text revision #{index + 1}")
      end

      page.current_window.resize_to(1920, 500)
      visit public_send("changes_#{record.route_name}_path", record.records_for_polymorphic_paths)

      expect(page).to have_css("#catalog_changes > li", count: per_page)
      expect(page).not_to have_content("Created #{type}")
      scroll_to find("turbo-frame#load_more_changes", visible: :all), align: :center

      expect(page).to have_css("#catalog_changes > li", count: per_page * 2)
      expect(page).not_to have_content("Created #{type}")
      next_path = public_send("load_more_changes_#{record.route_name}_path",
        record.records_for_polymorphic_paths.merge(page: 3, format: :turbo_stream))
      next_loader = find("turbo-frame#load_more_changes[src='#{next_path}']", visible: :all)
      scroll_to next_loader, align: :center

      expect(page).to have_css("#catalog_changes > li", count: per_page * 2 + 1)
      expect(page).to have_css("#catalog_changes > li:last-child summary", text: "Created #{type}")
      expect(page).to have_no_css("turbo-frame#load_more_changes", visible: :all)
    end
  end
end
