require "rails_helper"

RSpec.describe "Uploads controller", type: :system, js: true do
  let(:user) { FactoryBot.create(:user, :confirmed) }
  let(:person) { FactoryBot.create(:person) }

  before do
    sign_in(user)
    visit images_person_path(person)
  end

  it "shows the loading state until the request succeeds" do
    page.execute_script <<~JS
      const originalFetch = window.fetch.bind(window);
      window.fetch = (url, options) => {
        if (url === '/uploads') {
          return new Promise((resolve, reject) => {
            window.resumeImageUpload = () => originalFetch(url, options).then(resolve, reject);
          });
        }
        return originalFetch(url, options);
      };
    JS
    attach_file "images_upload_input", Rails.root.join("spec/support/assets/300x450.png")

    within "[data-uploads-target='statuses']" do
      expect(page).to have_content("Uploading 300x450.png...")
      expect(page).to have_css(".loading", count: 1)
      expect(page).not_to have_css(".success-icon")
    end
    expect(page).not_to have_css("[data-uploads-target='images'] article")

    page.execute_script("window.resumeImageUpload()")

    within "[data-uploads-target='statuses']" do
      expect(page).to have_content("300x450.png uploaded")
      expect(page).to have_css(".success-icon", count: 1)
      expect(page).not_to have_css(".loading")
    end
    expect(page).to have_css("[data-uploads-target='images'] article", count: 1)
  end

  it "shows a failed upload without adding a card when the network request fails" do
    page.execute_script <<~JS
      const originalFetch = window.fetch.bind(window);
      window.fetch = (url, options) => url === '/uploads'
        ? Promise.reject(new Error('Simulated upload network failure'))
        : originalFetch(url, options);
    JS

    attach_file "images_upload_input", Rails.root.join("spec/support/assets/300x450.png")

    within "[data-uploads-target='statuses']" do
      expect(page).to have_content("300x450.png: Upload failed")
      expect(page).not_to have_css(".loading")
    end
    expect(page).not_to have_css("[data-uploads-target='images'] article")
    expect(person.images).not_to be_attached
    assert_no_console_errors(page, CSS + ["Simulated upload network failure"])
  end
end
