require "rails_helper"

RSpec.describe "Gallery image voting", type: :system, js: true do
  let(:user) { FactoryBot.create(:user, :confirmed) }
  let(:person) { FactoryBot.create(:person) }

  def attach_image(filename)
    File.open(Rails.root.join("spec/support/assets/300x450.png")) do |file|
      person.images.attach(io: file, filename:, content_type: "image/png")
    end
    person.images.attachments.last
  end

  def card_selector(image)
    "article[data-image-attachment-id='#{image.id}']"
  end

  it "keeps cards in place while voting and applies the new rank on reload" do
    first = attach_image("first.png")
    second = attach_image("second.png")
    sign_in(user)
    visit images_person_galleries_path(person)

    expect(page).to have_css("#{card_selector(first)}:first-child")
    within(card_selector(second)) do
      expect(page).to have_css("button[data-image-vote=like] i.ph.ph-thumbs-up")
      expect(page).to have_css("button[data-image-vote=dislike] i.ph.ph-thumbs-down")
      find("button[aria-label=Like]").click
      expect(page).to have_css("button[data-image-vote=like][aria-pressed=true]", text: "1")
      expect(page).to have_css("button[data-image-vote=like] i.ph-fill.ph-thumbs-up")
    end
    expect(page).to have_css("#{card_selector(first)}:first-child")
    expect(person.reload.image).to eq(second)

    refresh
    expect(page).to have_css("#{card_selector(second)}:first-child")

    within(card_selector(second)) do
      find("button[aria-label=Dislike]").click
      expect(page).to have_css("button[data-image-vote=dislike][aria-pressed=true]", text: "1")
      expect(page).to have_css("button[data-image-vote=like][aria-pressed=false]", text: "0")
      expect(page).to have_css("button[data-image-vote=like] i.ph.ph-thumbs-up")
      expect(page).to have_css("button[data-image-vote=dislike] i.ph-fill.ph-thumbs-down")
    end
    expect(page).to have_css("#{card_selector(second)}:first-child")

    within(card_selector(second)) do
      find("button[aria-label=Dislike]").click
      expect(page).to have_css("button[data-image-vote=dislike][aria-pressed=false]", text: "0")
      expect(page).to have_css("button[data-image-vote=dislike] i.ph.ph-thumbs-down")
    end
    expect(page).to have_css("#{card_selector(second)}:first-child")
    expect(person.reload.image).to eq(first)
  end

  it "appends an upload without moving the existing cards and ranks it on the next load" do
    disliked = attach_image("disliked.png")
    disliked.reactions.create!(user: FactoryBot.create(:user), kind: :dislike)
    sign_in(user)
    visit images_person_path(person)

    attach_file "images_upload_input", Rails.root.join("spec/support/assets/300x450.png")

    expect(page).to have_text("300x450.png uploaded")
    expect(page).to have_css("[data-uploads-target=images] > article:last-child img[src*='300x450.png']")
    expect(page).to have_css("#{card_selector(disliked)}:first-child")
    within("[data-uploads-target=images] > article:last-child") do
      find("button[aria-label=Like]").click
      expect(page).to have_css("button[data-image-vote=like][aria-pressed=true]", text: "1")
    end

    visit images_person_galleries_path(person)
    expect(page).to have_css("[data-controller=image-gallery] > article:first-child button[data-image-vote=like][aria-pressed=true]", text: "1")
  end

  it "uses the new winner on the gallery, editor, preview, record page, search, and catalogue" do
    first = attach_image("original.png")
    winner = attach_image("winner.png")
    results = SearchPresenter::TABS.keys.map do |tab|
      if tab == :people
        {"hits" => [{"document" => {"id" => person.id}}], "found" => 1}
      else
        {"hits" => [], "found" => 0}
      end
    end
    allow(Typesense.client.multi_search).to receive(:perform).and_return("results" => results)
    sign_in(user)

    visit person_path(person)
    expect(page).to have_css("img.max-h-40[src*='original.png']")

    visit images_person_galleries_path(person)
    expect(page).to have_css("#{card_selector(first)}:first-child")
    within(card_selector(winner)) do
      find("button[aria-label=Like]").click
      expect(page).to have_css("button[data-image-vote=like][aria-pressed=true]", text: "1")
    end
    refresh
    expect(page).to have_css("#{card_selector(winner)}:first-child")

    visit images_person_path(person)
    expect(page).to have_css("[data-uploads-target=images] > #{card_selector(winner)}:first-child")

    visit person_path(person)
    expect(page).to have_css("img.max-h-40[src*='winner.png']")
    expect(page).to have_css("#tab0 ~ div .overflow-x-scroll > div:first-child img[src*='winner.png']")

    visit search_index_path(q: person.translated_name)
    expect(page).to have_css("a[href='#{person_path(person)}'] img[src*='winner.png']")

    visit people_path
    expect(page).to have_css("turbo-frame#people a[href='#{person_path(person)}'] img[src*='winner.png']")
  end
end
