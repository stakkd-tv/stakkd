# frozen_string_literal: true

require "rails_helper"

RSpec.feature "Stack controls", type: :system, js: true do
  def expect_stack_item_titles(*titles)
    expect_stack_items_loaded
    expect(page).to have_css("#stack_items h5.stack-item", count: titles.size)
    titles.each_with_index do |title, index|
      expect(page).to have_css("#stack_items > :nth-child(#{index + 1}) h5.stack-item", exact_text: title)
    end
  end

  def expect_stack_items_loaded
    # Also wait when successive filters both return an empty list.
    expect(page).to have_css("turbo-frame#stack_items:not([busy])", visible: :all)
  end

  def ordered_position_detail
    page.all(".stackItem-position").map(&:text)
  end

  def expect_stack_item_order(*items)
    expect_stack_items_loaded
    cards = items.map { |item| ".StackItem_#{item.id}_card" }.join(" + ")
    expect(page).to have_css "#stack_items > #{cards}"
    expect(page).to have_css "#stack_items h5.stack-item", count: items.size
  end

  def move(element, to:)
    page.driver.browser.action
      .move_to(element.native)
      .click_and_hold
      .move_by(0, 10)
      .perform
    # Let the native drag start before moving over the destination.
    expect(page).to have_css("#stack_items > .opacity-50")
    page.driver.browser.action
      .move_to(to.native)
      .release
      .perform
  end

  def expect_reordering_available
    expect(page).not_to have_css "button[data-stack-controls-target='reorderingButton'][disabled]"
    expect(page).to have_css "button[data-stack-controls-target='reorderingButton']"
  end

  def expect_reordering_enabled(drag_handle_count:)
    expect(page).to have_css "i.ph-fill.ph-arrows-out-cardinal[data-enabled='true']"
    expect_reordering_available
    expect(page).to have_css "i.drag-handle", count: drag_handle_count
  end

  def expect_reordering_disabled
    expect(page).to have_css "i.ph-fill.ph-arrows-out-cardinal[data-enabled='false']"
    expect(page).to have_css "button[data-stack-controls-target='reorderingButton'][disabled]"
    expect(page).not_to have_css "i.drag-handle"
  end

  shared_examples_for "stack controls" do
    scenario "interacting with the stack controls" do
      movie = FactoryBot.create(:movie, translated_title: "King of the Hill")
      FactoryBot.create(:stack_item, stack:, added_at: 3.seconds.ago, position: 2, item: movie)
      show = FactoryBot.create(:show, translated_title: "The Dark Knight")
      FactoryBot.create(:stack_item, stack:, added_at: 2.seconds.ago, position: 1, item: show)
      visit path_helper.call(*path_args)

      # Inputs are set to default
      expect(page).to have_content(stack.name)
      expect(page).to have_css("option[selected][value='added_at']")
      expect(page).to have_css("i[data-direction='asc']")
      expect_stack_item_titles("King of the Hill", "The Dark Knight")

      # Reordering is not possible, as not signed in as stack creator
      expect(page).not_to have_css "button[data-stack-controls-target='reorderingButton']"

      # Changing sorting method updates DOM and url
      slim_select "Position", from: "sort"
      expect_stack_item_titles("The Dark Knight", "King of the Hill")
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "asc", sort: "position"))

      # Changing direction updates DOM and url
      page.find("i[data-direction='asc']").click
      expect_stack_item_titles("King of the Hill", "The Dark Knight")
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "desc", sort: "position"))

      # Changing filters
      # Initial filters are empty
      expect(page).to have_css "div.ss-placeholder", text: "Filters"
      # Select Episodes
      slim_select "Episodes", from: "filters"
      expect_stack_item_titles
      # Both Episodes and Seasons are selected
      slim_select "Seasons", from: "filters"
      expect_stack_item_titles
      # Episodes, Seasons and Shows are selected
      slim_select "Shows", from: "filters"
      expect_stack_item_titles("The Dark Knight")
      # All media types selected
      slim_select "Movies", from: "filters"
      expect_stack_item_titles("King of the Hill", "The Dark Knight")
      # Remove Shows from filter
      slim_select "Shows", from: "filters"
      expect_stack_item_titles("King of the Hill")
    end

    scenario "sorting mixed media by popularity" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show:)
      episode = FactoryBot.create(:episode, season:)
      movie = FactoryBot.create(:movie)
      show_entry = FactoryBot.create(:stack_item, stack:, item: show, added_at: 4.minutes.ago)
      movie_entry = FactoryBot.create(:stack_item, stack:, item: movie, added_at: 3.minutes.ago)
      episode_entry = FactoryBot.create(:stack_item, stack:, item: episode, added_at: 2.minutes.ago)
      season_entry = FactoryBot.create(:stack_item, stack:, item: season, added_at: 1.minute.ago)
      FactoryBot.create(:popularity, item: show, score: 10)
      FactoryBot.create(:popularity, item: movie, score: 5)

      visit path_helper.call(*path_args)
      expect_stack_item_order(show_entry, movie_entry, episode_entry, season_entry)

      slim_select "Popularity", from: "sort"
      expect_stack_item_order(movie_entry, show_entry, episode_entry, season_entry)
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "asc", sort: "popularity"))

      page.find("i[data-direction='asc']").click
      expect_stack_item_order(show_entry, episode_entry, season_entry, movie_entry)
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "desc", sort: "popularity"))
    end

    scenario "sorting mixed media by average rating" do
      show = FactoryBot.create(:show)
      season = FactoryBot.create(:season, show:)
      episode = FactoryBot.create(:episode, season:)
      movie = FactoryBot.create(:movie)
      show_entry = FactoryBot.create(:stack_item, stack:, item: show, added_at: 4.minutes.ago)
      movie_entry = FactoryBot.create(:stack_item, stack:, item: movie, added_at: 3.minutes.ago)
      episode_entry = FactoryBot.create(:stack_item, stack:, item: episode, added_at: 2.minutes.ago)
      season_entry = FactoryBot.create(:stack_item, stack:, item: season, added_at: 1.minute.ago)
      FactoryBot.create(:rating, item: show, score: 9)
      FactoryBot.create(:rating, item: episode, score: 7)
      FactoryBot.create(:rating, item: movie, score: 5)

      visit path_helper.call(*path_args)
      expect_stack_item_order(show_entry, movie_entry, episode_entry, season_entry)

      # Sorting rating
      slim_select "Average rating", from: "sort"
      expect_stack_item_order(movie_entry, episode_entry, show_entry, season_entry)
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "asc", sort: "average_rating"))

      page.find("i[data-direction='asc']").click
      expect_stack_item_order(show_entry, episode_entry, movie_entry, season_entry)
      expect(page).to have_current_path(path_helper.call(*path_args, direction: "desc", sort: "average_rating"))

      stack.update!(sorting_method: "average_rating", sorting_direction: "desc")
      visit path_helper.call(*path_args)
      expect_stack_item_order(show_entry, episode_entry, movie_entry, season_entry)
    end
  end

  context "for user stack" do
    let(:stack) { FactoryBot.create(:stack, name: "Ranking of Kings", sorting_method: "added_at", sorting_direction: "asc") }
    let(:path_helper) { method(:user_stack_path) }
    let(:path_args) { [stack.user, stack] }

    it_behaves_like "stack controls"
  end

  context "for official stack" do
    let(:stack) { FactoryBot.create(:stack, name: "Ranking of Kings", sorting_method: "added_at", sorting_direction: "asc", user: nil) }
    let(:path_helper) { method(:official_stack_path) }
    let(:path_args) { [stack] }

    it_behaves_like "stack controls"
  end

  context "for a watchlist" do
    let(:user) { FactoryBot.create(:user) }
    let(:stack) { user.watchlist! }
    let(:path_helper) { method(:watchlist_user_path) }
    let(:path_args) { [user] }

    before do
      stack.update(sorting_method: "added_at", sorting_direction: "asc")
    end

    it_behaves_like "stack controls"
  end

  scenario "reordering" do
    stack = FactoryBot.create(:stack, name: "Ranking of Kings", sorting_method: "added_at", sorting_direction: "asc")
    StackItem.acts_as_list_no_update do
      movie = FactoryBot.create(:movie, translated_title: "King of the Hill")
      @stack_item1 = FactoryBot.create(:stack_item, stack:, added_at: 3.seconds.ago, position: 2, item: movie)
      show = FactoryBot.create(:show, translated_title: "The Dark Knight")
      @stack_item2 = FactoryBot.create(:stack_item, stack:, added_at: 2.seconds.ago, position: 1, item: show)
    end
    stack.user.update(confirmed_at: Time.current)
    sign_in(stack.user)
    visit user_stack_path(stack, user_id: stack.user)

    # Reordering is not possible on page load due to default sorting method being added_at
    expect(page).to have_css "button[data-stack-controls-target='reorderingButton'][disabled]"

    stack.update(sorting_method: "position")
    page.refresh

    # Reordering is now possible on page load as default sorting method is now position
    expect_reordering_available

    # Drag handles are not visible by default
    expect(page).not_to have_css "i.drag-handle"

    # Enabling reordering updates the icon and displays drag handles
    click_button "Reorder items"
    expect_reordering_enabled(drag_handle_count: 2)

    # Interacting with sort direction while reordering is enabled disables it
    page.find("i[data-direction='asc']").click
    expect_reordering_disabled
    expect_stack_item_order(@stack_item1, @stack_item2)
    page.find("i[data-direction='desc']").click
    expect_stack_item_order(@stack_item2, @stack_item1)
    expect_reordering_available

    # Interacting with sorting method while reordering is enabled disables it
    click_button "Reorder items"
    expect_reordering_enabled(drag_handle_count: 2)
    slim_select "Added at", from: "sort"
    expect_reordering_disabled
    expect_stack_item_order(@stack_item1, @stack_item2)
    slim_select "Position", from: "sort"
    expect_stack_item_order(@stack_item2, @stack_item1)
    expect_reordering_available

    # Interacting with filters while reordering is enabled disables it
    click_button "Reorder items"
    expect_reordering_enabled(drag_handle_count: 2)
    slim_select "Shows", from: "filters"
    expect_reordering_disabled
    expect_stack_item_order(@stack_item2)
    slim_select "Shows", from: "filters" # Reset filters
    expect_stack_item_order(@stack_item2, @stack_item1)
    expect_reordering_available

    # Now reorder the second item to be the first
    expect(@stack_item1.reload.position).to eq 2
    expect(@stack_item2.reload.position).to eq 1
    click_button "Reorder items"
    expect_reordering_enabled(drag_handle_count: 2)
    expect_stack_item_titles("The Dark Knight", "King of the Hill")
    expect(ordered_position_detail).to eq(["1", "2"])
    drag_handle = find_all(".drag-handle").last
    target = find("#stack_items > .StackItem_#{@stack_item2.id}_card")
    move drag_handle, to: target
    expect_stack_item_order(@stack_item1, @stack_item2)
    expect_stack_item_titles("King of the Hill", "The Dark Knight")
    # It keeps the sorting detail up to date for all items in the stack
    # Position labels update after the PATCH completes, unlike the DOM order.
    expect(page).to have_css(".StackItem_#{@stack_item1.id}_card .stackItem-position", exact_text: "1")
    expect(ordered_position_detail).to eq(["1", "2"])
    expect(@stack_item1.reload.position).to eq 1
    expect(@stack_item2.reload.position).to eq 2
  end
end
