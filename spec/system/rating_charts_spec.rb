require "rails_helper"

RSpec.feature "Rating charts", type: :system, js: true do
  scenario "expanding, inspecting and reopening a chart preserves its selected item" do
    first = FactoryBot.create(:season)
    second = FactoryBot.create(:season, show: first.show, number: 2, translated_name: "Season 2")
    FactoryBot.create(:rating, item: first, score: 7)
    FactoryBot.create(:rating, item: second, score: 9)

    visit show_path(first.show)

    chart = find("details[data-controller='rating-chart']")
    expect(chart).to have_no_css("canvas", visible: :all)
    chart.find("summary").click
    expect(chart).to have_css("canvas", count: 1)

    slim_select "Season 2", from: "rating-chart-item"
    expect(chart).to have_link("Season 2", href: show_season_path(second, show_id: first.show))
    expect(chart).to have_css("[data-rating-chart-target='summary']", text: "9.0 / 10 · 1 rating")

    chart.find("summary").click
    expect(chart).to have_no_css("canvas")
    chart.find("summary").click
    expect(chart).to have_css("canvas", count: 1)
    expect(chart).to have_link("Season 2", href: show_season_path(second, show_id: first.show))
  end
end
