RSpec.shared_examples "image uploads" do |type, *fields|
  fields.each do |field|
    scenario "uploading #{field} displays the uploader's card and preserves it after refresh" do
      record = FactoryBot.create(type)
      filename = case field
      when :backgrounds then "1280x720.png"
      when :logos then "400x400.png"
      else "300x450.png"
      end
      File.open(Rails.root.join("spec/support/assets/400x400.png")) do |avatar|
        user.profile_picture.attach(io: avatar, filename: "uploader-avatar.png", content_type: "image/png")
      end

      visit public_send("#{field}_#{record.route_name}_path", record.records_for_polymorphic_paths)
      attach_file "#{field}_upload_input", Rails.root.join("spec/support/assets", filename)

      expect(page).to have_content("#{filename} uploaded")
      within "[data-uploads-target='images']" do
        expect(page).to have_css("article", count: 1)
        expect(page).to have_css("img[src*='#{filename}']")
        expect(page).to have_css("img[src*='uploader-avatar.png']")
        expect(page).to have_link(user.username, href: user_path(user))
        expect(page).to have_css("button[data-image-vote]:enabled", count: 2)
        expect(page).to have_css("button[aria-label='Report — coming soon'][disabled]")
      end
      expect(record.public_send(field).first.blob.uploaded_by).to eq user

      refresh

      within "[data-uploads-target='images']" do
        expect(page).to have_css("article", count: 1)
        expect(page).to have_css("img[src*='#{filename}']")
        expect(page).to have_css("img[src*='uploader-avatar.png']")
        expect(page).to have_css("button[data-image-vote]:enabled", count: 2)
        expect(page).to have_css("button[aria-label='Report — coming soon'][disabled]")
        click_link user.username
      end

      expect(page).to have_current_path(user_path(user))
    end
  end
end
