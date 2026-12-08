# frozen_string_literal: true

require "rails_helper"
require_relative "shared_examples/editor_navigation"
require_relative "shared_examples/image_uploads"

RSpec.feature "Episode form", type: :system, js: true do
  let(:user) { FactoryBot.create(:user, :confirmed) }

  before do
    @show = FactoryBot.create(:show)
    @season = @show.seasons.first

    FactoryBot.create(:person, translated_name: "John Doe")
    @obi = FactoryBot.create(:person, translated_name: "Obi Wan")

    FactoryBot.create(:job, name: "Actor")
    @producer = FactoryBot.create(:job, name: "Producer")

    sign_in(user)
  end

  include_examples "editor navigation", :episode, "Videos", "Crew"
  it_behaves_like "image uploads", :episode, :backgrounds

  scenario "Using the episode form", :ignore_form_failures do
    visit show_season_path(@show, @season)
    expect(page).to have_content(@season.translated_name)

    # Prefills fields
    click_link "New episode"
    expect(page).to have_css("input[name='episode[translated_name]'][value='Episode 1']")
    expect(page).to have_css("input[name='episode[original_name]'][value='Episode 1']")
    expect(page).to have_css("input[name='episode[number]'][value='1']")

    # Errors
    fill_in "episode_translated_name", with: " "
    fill_in "episode_original_name", with: " "
    fill_in "episode_number", with: "1"
    click_button "Save"
    expect(page).to have_content("Translated name can't be blank")
    expect(page).to have_content("Original name can't be blank")

    # Details
    fill_in "episode_translated_name", with: "Test name"
    fill_in "episode_original_name", with: "Original name"
    fill_in "episode_number", with: "1"
    slim_select "Season finale", from: "episode_type"
    click_button "Save"
    expect(page).to have_content("Episode was successfully created.")
    episode = Episode.includes(:videos).last
    expect(episode.episode_type).to eq "season finale"

    # Backgrounds
    click_link "Backgrounds"
    expect(page).to have_css("a[data-active='true']", text: "Backgrounds")
    expect(page).to have_content("Width must be between 1280px and 3840px")
    attach_file "upload_input", [Rails.root.join("spec/support/assets/1279x719.png"), Rails.root.join("spec/support/assets/1280x720.png")]
    using_wait_time 5 do
      expect(page).to have_content("1280x720.png uploaded")
      expect(page).to have_content("1279x719.png: Width must be between 1280px and 3840px, Height must be between 720px and 2160px")
    end
    expect(page).to have_css("img[src*='1280x720.png']")
    expect(page).not_to have_css("img[src*='1279x719.png']")

    # Guest Stars
    click_link "Guest Stars"
    expect(page).to have_css("a[data-active='true']", text: "Guest Stars")
    expect(page).to have_content("Add a guest star")
    stub_live_search("obi wan", @obi, :translated_name)
    fill_in "person", with: "obi wan"
    expect(page).to have_css("li.p-2", text: "Obi Wan")
    expect(page).not_to have_css("li.p-2", text: "John Doe") # Applies searching
    find("li.p-2", text: "Obi Wan").click
    fill_in "cast_member_character", with: "Test character"
    click_button "Save"
    using_wait_time 5 do
      expect(page).to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).to have_css "div.tabulator-cell", text: "Test character"
      expect(episode.reload.guest_stars.count).to eq 1
    end
    character_cell = find("div.tabulator-cell", text: "Test character")
    character_cell.click
    find("input:focus").send_keys([:control, "a"], :backspace)
    find("input:focus").send_keys("New character", :enter)
    using_wait_time 5 do
      expect(page).to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).to have_css "div.tabulator-cell", text: "New character"
    end
    find("div.tabulator-cell>svg").click
    using_wait_time 5 do
      expect(page).not_to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).not_to have_css "div.tabulator-cell", text: "New character"
      expect(episode.reload.guest_stars).to eq []
    end

    # Crew Members
    click_link "Crew"
    expect(page).to have_css("a[data-active='true']", text: "Crew")
    expect(page).to have_content("Add a crew member")
    stub_live_search("obi wan", @obi, :translated_name)
    fill_in "person", with: "obi wan"
    expect(page).to have_css("li.p-2", text: "Obi Wan")
    expect(page).not_to have_css("li.p-2", text: "John Doe") # Applies searching
    find("li.p-2", text: "Obi Wan").click
    stub_live_search("producer", @producer, :name, :department)
    fill_in "job", with: "producer"
    expect(page).to have_css("li.p-2", text: "Producer")
    expect(page).not_to have_css("li.p-2", text: "Actor") # Applies searching
    find("li.p-2", text: "Producer").click
    click_button "Save"
    using_wait_time 5 do
      expect(page).to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).to have_css "div.tabulator-cell", text: "Producer"
      expect(episode.reload.crew_members.count).to eq 1
    end
    job_cell = find("div.tabulator-cell", text: "Producer")
    job_cell.click
    find("div.dropdown-option", text: "Actor").click
    using_wait_time 5 do
      expect(page).to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).to have_css "div.tabulator-cell", text: "Actor"
    end
    find("div.tabulator-cell>svg").click
    using_wait_time 5 do
      expect(page).not_to have_css "div.tabulator-cell", text: "Obi Wan"
      expect(page).not_to have_css "div.tabulator-cell", text: "Actor"
      expect(episode.reload.crew_members).to eq []
    end

    # Videos
    click_link "Videos"
    expect(page).to have_css("a[data-active='true']", text: "Videos")
    slim_select "YouTube", from: "video_source"
    fill_in "video_source_key", with: "abc123"
    slim_select "Trailer", from: "video_type"
    allow_any_instance_of(Videos::YouTube).to receive(:title).and_return("YouTube Trailer")
    allow_any_instance_of(Videos::YouTube).to receive(:thumbnail_url).and_return("https://example.com/thumbnail.jpg")
    click_button "Save"
    using_wait_time 5 do
      expect(page).to have_css "div.tabulator-cell", text: "abc123"
      expect(page).to have_css "div.tabulator-cell", text: "YouTube Trailer"
      expect(episode.videos.count).to eq 1
    end
    video = Video.includes(:record).first
    expect(video.source).to eq "YouTube"
    expect(video.source_key).to eq "abc123"
    expect(video.type).to eq "Trailer"
    expect(video.name).to eq "YouTube Trailer"
    expect(video.thumbnail_url).to eq "https://example.com/thumbnail.jpg"
    expect(video.record).to eq episode
    find("div.tabulator-cell>svg").click
    using_wait_time 5 do
      expect(page).not_to have_css "div.tabulator-cell", text: "abc123"
      expect(page).not_to have_css "div.tabulator-cell", text: "YouTube Trailer"
      expect(episode.videos).to eq []
    end
  end
end
