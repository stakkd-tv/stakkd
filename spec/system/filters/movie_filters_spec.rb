# frozen_string_literal: true

require "rails_helper"

RSpec.feature "Movie filters", type: :system, js: true do
  scenario "Filtering movies" do
    action = FactoryBot.create(:genre, name: "Action")
    comedy = FactoryBot.create(:genre, name: "Comedy")
    uk = FactoryBot.create(:country, code: "UK", translated_name: "Great Britain")
    us = FactoryBot.create(:country, code: "US", translated_name: "United States")
    company = FactoryBot.create(:company, name: "Universal Pictures")
    FactoryBot.create(
      :movie,
      translated_title: "Ready Player One",
      genres: [action],
      releases: [FactoryBot.build(:release, type: Release::DIGITAL, date: "2025-01-01", certification: FactoryBot.build(:certification, code: "PG", country: uk))],
      country: uk,
      keyword_list: ["ready player one"],
      companies: [company]
    )
    FactoryBot.create(
      :movie,
      translated_title: "Jurassic Park",
      genres: [comedy],
      releases: [FactoryBot.build(:release, type: Release::THEATRICAL, date: "2025-01-01", certification: FactoryBot.build(:certification, code: "NR", country: us))],
      country: us,
      keyword_list: ["jurassic"]
    )

    visit movies_path

    # Filtering releases
    slim_select "Digital", from: "release_type"
    fill_in "release_date_from", with: Date.new(2025, 1, 1)
    fill_in "release_date_to", with: Date.new(2025, 1, 1)
    click_button "Apply filter"
    expect(page).to have_content("Ready Player One")
    expect(page).not_to have_content("Jurassic Park")
    slim_select "Theatrical", from: "release_type"
    fill_in "release_date_from", with: Date.new(2025, 1, 1)
    fill_in "release_date_to", with: Date.new(2025, 1, 1)
    click_button "Apply filter"
    expect(page).to have_content("Jurassic Park")
    expect(page).not_to have_content("Ready Player One")
    slim_select "All Releases", from: "release_type"
    fill_in "release_date_from", with: Date.new(2025, 1, 1)
    fill_in "release_date_to", with: Date.new(2025, 1, 1)
    click_button "Apply filter"
    expect(page).to have_content("Jurassic Park")
    expect(page).to have_content("Ready Player One")
    fill_in "release_date_from", with: ""
    fill_in "release_date_to", with: ""
    click_button "Apply filter"

    # Filtering genres
    # The checkboxes are not visible and can only be clicked from label
    find("label", text: "Action").click # Check "Action"
    click_button "Apply filter"
    expect(page).to have_content("Ready Player One")
    expect(page).not_to have_content("Jurassic Park")
    find("label", text: "Action").click # Uncheck
    click_button "Apply filter"
    expect(page).to have_content("Jurassic Park")
    expect(page).to have_content("Ready Player One")

    # Filtering companies
    stub_live_search("Universal", company, :name)
    fill_in "company", with: "Universal"
    expect(page).to have_css "li.p-2", text: "Universal"
    find("li.p-2", text: "Universal").click
    expect(page).to have_content("Selected: Universal Pictures")
    click_button "Apply filter"
    expect(page).to have_content("Ready Player One")
    expect(page).not_to have_content("Jurassic Park")
    fill_in "company", with: ""
    expect(page).to have_content("Nothing selected")
    click_button "Apply filter"
    expect(page).to have_content("Jurassic Park")
    expect(page).to have_content("Ready Player One")

    # Filtering country
    slim_select "Great Britain", from: "country_id"
    click_button "Apply filter"
    expect(page).to have_content("Ready Player One")
    expect(page).not_to have_content("Jurassic Park")
    slim_select "None selected", from: "country_id"
    click_button "Apply filter"
    expect(page).to have_content("Jurassic Park")
    expect(page).to have_content("Ready Player One")

    # Certifications
    find("div.ss-main.certification_ids").click
    expect(page).to have_css("div.ss-option", text: "UK - PG")
    expect(page).to have_css("div.ss-option", text: "US - NR")
    find_all("div.ss-search>input").first.send_keys("PG")
    expect(page).to have_css("div.ss-option", text: "UK - PG")
    expect(page).not_to have_css("div.ss-option", text: "US - NR")
    find("div.ss-option", text: "UK - PG").click
    expect(page).to have_css("div.ss-value-text", text: "UK - PG")
    click_button "Apply filter"
    expect(page).to have_content("Ready Player One")
    expect(page).not_to have_content("Jurassic Park")
    find_all("div.ss-value-delete").first.click
    expect(page).not_to have_css("div.ss-value-text", text: "UK - PG")

    # Keywords
    find("div.ss-main.keywords").click
    expect(page).to have_css("div.ss-option", text: "ready player one")
    expect(page).to have_css("div.ss-option", text: "jurassic")
    find_all("div.ss-search>input").last.send_keys("Hello there")
    expect(page).to have_content("Press \"Enter\" to add Hello there")
    find_all("div.ss-addable").last.click
    expect(page).to have_css("div.ss-value-text", text: "Hello there")
    click_button "Apply filter"
    expect(page).not_to have_content("Jurassic Park")
    expect(page).not_to have_content("Ready Player One")
    find_all("div.ss-value-delete").last.click
    expect(page).not_to have_css("div.ss-value-text", text: "Hello there")
    find_all("div.ss-main").last.click
    find_all("div.ss-search>input").last.send_keys("ready player one")
    expect(page).to have_css("div.ss-option", text: "ready player one")
    find("div.ss-option", text: "ready player one").click
    click_button "Apply filter"
    expect(page).to have_css("#movies h3", count: 1)
    expect(page).to have_css("#movies h3", exact_text: "Ready Player One")
  end

  scenario "Sorting movies" do
    action = FactoryBot.create(:genre, name: "Action")
    comedy = FactoryBot.create(:genre, name: "Comedy")
    uk = FactoryBot.create(:country, code: "UK", translated_name: "Great Britain")
    us = FactoryBot.create(:country, code: "US", translated_name: "United States")
    movie1 = FactoryBot.create(
      :movie,
      translated_title: "Ready Player One",
      genres: [action],
      releases: [FactoryBot.build(:release, type: Release::DIGITAL, date: "2025-01-01", certification: FactoryBot.build(:certification, code: "PG", country: uk))],
      country: uk,
      keyword_list: ["ready player one"]
    )
    movie2 = FactoryBot.create(
      :movie,
      translated_title: "Jurassic Park",
      genres: [comedy],
      releases: [FactoryBot.build(:release, type: Release::THEATRICAL, date: "2025-01-02", certification: FactoryBot.build(:certification, code: "NR", country: us))],
      country: us,
      keyword_list: ["jurassic"]
    )
    FactoryBot.create(:popularity, item: movie2, score: 10)
    FactoryBot.create(:rating, item: movie1, score: 9)
    FactoryBot.create(:rating, item: movie2, score: 6)

    visit movies_path

    # Sorting title
    slim_select "Title", from: "sort"
    click_button "Apply filter"
    sleep 0.5
    first_h3 = find_all("#movies h3")[0]
    second_h3 = find_all("#movies h3")[1]
    expect(first_h3.text).to eq "Jurassic Park"
    expect(second_h3.text).to eq "Ready Player One"

    # Sorting release date
    slim_select "Release Date", from: "sort"
    click_button "Apply filter"
    sleep 0.5
    first_h3 = find_all("#movies h3")[0]
    second_h3 = find_all("#movies h3")[1]
    expect(first_h3.text).to eq "Ready Player One"
    expect(second_h3.text).to eq "Jurassic Park"

    # Sorting popularity
    slim_select "Popularity", from: "sort"
    click_button "Apply filter"
    sleep 0.5
    first_h3 = find_all("#movies h3")[0]
    second_h3 = find_all("#movies h3")[1]
    expect(first_h3.text).to eq "Jurassic Park"
    expect(second_h3.text).to eq "Ready Player One"

    # Sorting rating
    slim_select "Average rating", from: "sort"
    click_button "Apply filter"
    sleep 0.5
    first_h3 = find_all("#movies h3")[0]
    second_h3 = find_all("#movies h3")[1]
    expect(first_h3.text).to eq "Ready Player One"
    expect(second_h3.text).to eq "Jurassic Park"
  end

  scenario "Filtering movies with load more" do
    action = FactoryBot.create(:genre, name: "Action")
    comedy = FactoryBot.create(:genre, name: "Comedy")
    36.times do
      FactoryBot.create(
        :movie,
        translated_title: "Jurassic Park",
        genres: [action]
      )
    end
    FactoryBot.create(
      :movie,
      # Purposefully use a name that will appear at the end of results ordered by name, this is so that
      # we can test that it never appears regardless of what page we're on and to ensure that this record
      # will not appear on page 1 (would not appear before we scroll).
      translated_title: "Zombie Zombie Zombie",
      genres: [comedy]
    )

    visit movies_path

    # It applies filter when loading more (Never displays Zombie Zombie Zombie)
    find("label", text: "Action").click # Check "Action"
    click_button "Apply filter"
    expect(page).to have_css("h3", text: "Jurassic Park", count: 12)
    expect(page).not_to have_content("Zombie Zombie Zombie")
    page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
    sleep 1 # This is dirty. We need this here so that we don't trigger any false positives
    expect(page).to have_css("h3", text: "Jurassic Park", count: 24)
    expect(page).not_to have_content("Zombie Zombie Zombie")
    page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
    sleep 1
    expect(page).to have_css("h3", text: "Jurassic Park", count: 36)
    expect(page).not_to have_content("Zombie Zombie Zombie")
    page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
    sleep 1
    expect(page).to have_css("h3", text: "Jurassic Park", count: 36)
    expect(page).not_to have_content("Zombie Zombie Zombie") # The result NEVER appears
  end
end
