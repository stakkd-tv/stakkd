# frozen_string_literal: true

require "rails_helper"

RSpec.feature "Profile navigation", type: :system, js: true do
  let(:user) { FactoryBot.create(:user, :confirmed, biography: "Always looking for a good movie.") }

  scenario "showing and dismissing a private watchlist alert after navigating from another profile section" do
    user.watchlist!.update!(private: true)
    visit user_history_index_path(user)

    click_link "Watchlist", exact: true
    expect(page).to have_current_path(user_path(user))
    expect(page).to have_content user.biography
    expect(page).to have_css "[data-controller='flash-item']", text: "This user's watchlist is private.", count: 1
    expect(page).to have_css "a[data-active='true']", text: "Profile"

    find("[data-flash-item-target='remove']").click
    expect(page).not_to have_content "This user's watchlist is private."

    click_link "History", exact: true
    expect(page).to have_content "#{user.username}'s history"
    expect(page).not_to have_css "[data-controller='flash-item']"
  end

  scenario "showing a private watchlist alert once after a full-page redirect" do
    user.watchlist!.update!(private: true)
    visit watchlist_user_path(user)

    expect(page).to have_current_path(user_path(user))
    expect(page).to have_css "[data-controller='flash-item']", text: "This user's watchlist is private.", count: 1
  end

  scenario "browsing the profile sections" do
    visit user_path(user)
    expect(page).to have_content user.biography

    click_link "History", exact: true
    expect(page).to have_current_path(user_history_index_path(user))
    expect(page).to have_content "#{user.username}'s history"
    expect(page).not_to have_content user.biography

    click_link "Watchlist", exact: true
    expect(page).to have_current_path(watchlist_user_path(user))
    expect(page).to have_css "h4", text: "Watchlist"

    click_link "Collection", exact: true
    expect(page).to have_current_path(user_collection_path(user))
    expect(page).to have_content "No items in this collection yet."

    within "nav[aria-label='User profile']" do
      click_link "Stacks", exact: true
    end
    expect(page).to have_current_path(user_stacks_path(user))
    expect(page).to have_content "No stacks yet."

    click_link "Ratings", exact: true
    expect(page).to have_current_path(user_ratings_path(user))
    expect(page).to have_content "No ratings yet."
    expect(page).to have_css "a[data-active='true']", text: "Ratings"

    click_link "Profile", exact: true
    expect(page).to have_current_path(user_path(user))
    expect(page).to have_content user.biography
    expect(page).to have_css "a[data-active='true']", text: "Profile"
  end

  scenario "using Back and Forward between profile sections" do
    visit user_path(user)
    expect(page).to have_content user.biography
    click_link "Ratings", exact: true
    expect(page).to have_current_path(user_ratings_path(user))
    expect(page).to have_content "No ratings yet."

    page.go_back
    expect(page).to have_current_path(user_path(user))
    expect(page).to have_content user.biography
    expect(page).to have_css "a[data-active='true']", text: "Profile"

    page.go_forward
    expect(page).to have_current_path(user_ratings_path(user))
    expect(page).to have_content "No ratings yet."
    expect(page).to have_css "a[data-active='true']", text: "Ratings"
  end

  scenario "opening a movie from a directly visited and refreshed ratings page" do
    movie = FactoryBot.create(:movie, translated_title: "A rated movie")
    rating = FactoryBot.create(:rating, user:, item: movie)
    visit user_ratings_path(user)
    expect(page).to have_content "A rated movie"
    expect(page).to have_css "a[data-active='true']", text: "Ratings"

    page.refresh
    expect(page).to have_content "A rated movie"
    expect(page).to have_css "a[data-active='true']", text: "Ratings"

    within "#rating_#{rating.id}" do
      click_link "A rated movie", exact: true, match: :first
    end
    expect(page).to have_current_path(movie_path(movie))
    expect(page).to have_css "h3", text: "A rated movie"
  end
end
