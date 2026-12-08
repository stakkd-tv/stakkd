# frozen_string_literal: true

require "rails_helper"
require_relative "shared_examples/editor_navigation"
require_relative "shared_examples/image_uploads"

RSpec.feature "Company form", type: :system, js: true do
  let(:user) { FactoryBot.create(:user, :confirmed) }

  before do
    @uk = FactoryBot.create(:country, translated_name: "United Kingdom")
    @us = FactoryBot.create(:country, translated_name: "United States")
    sign_in(user)
  end

  include_examples "editor navigation", :company, "Logos", "Details", overflowing: false
  it_behaves_like "image uploads", :company, :logos

  scenario "Using the company form", :ignore_form_failures do
    visit companies_path
    expect(page).to have_content("Companies")

    # Errors
    click_link "Add a company"
    fill_in "company_name", with: " "
    click_button "Save"
    expect(page).to have_content("Name can't be blank")

    # Details
    fill_in "company_name", with: "Test company"
    fill_in "company_description", with: "Test description"
    fill_in "company_homepage", with: "https://example.com"
    slim_select "United States", from: "country_id"
    click_button "Save"
    expect(page).to have_content("Company was successfully created.")
    company = Company.includes(:country).last
    expect(company.country).to eq @us

    # Logos
    click_link "Logos"
    attach_file "upload_input", [Rails.root.join("spec/support/assets/400x400.png"), Rails.root.join("spec/support/assets/399x399.png")]
    # expect(page).to have_content("Uploading 400x400.png...")
    # expect(page).to have_content("Uploading 399x399.png...")
    using_wait_time 5 do
      expect(page).to have_content("400x400.png uploaded")
      expect(page).to have_content("399x399.png: Width must be between 400px and 3000px, Height must be between 400px and 3000px")
    end
    expect(page).to have_css("img[src*='400x400.png']")
    expect(page).not_to have_css("img[src*='399x399.png']")

    # Editing the company
    click_link "Test company"
    expect(page).to have_content("Test description")
    click_link "Edit"
    fill_in "company_name", with: "Test company UPDATE"
    fill_in "company_description", with: "Test description UPDATE"
    click_button "Save"
    expect(page).to have_content("Company was successfully updated.")
    # expect(page).to have_content("Test description UPDATE") # TODO: Re-enable this, it seems to be flakey
  end
end
