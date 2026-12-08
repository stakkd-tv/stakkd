require "rails_helper"

RSpec.describe "shared/_images_editor", type: :view do
  [[:person, :images, "aspect-2/3"], [:movie, :posters, "aspect-2/3"], [:movie, :backgrounds, "aspect-video"], [:company, :logos, "aspect-square"]].each do |factory, field, aspect|
    it "renders #{field} with attribution, profile links and placeholder actions" do
      user = FactoryBot.create(:user)
      record = FactoryBot.create(factory)
      record.public_send(field).attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      record.public_send(field).first.blob.update!(uploaded_by: user)

      render partial: "shared/images_editor", locals: {object: record, field:}

      expect(rendered).to have_link(user.username, href: user_path(user))
      expect(rendered).to have_css("article [class~='#{aspect}']")
      expect(rendered).to have_css("article button[disabled]", count: 3)
      expect(rendered).to have_css("[data-uploads-target='input'][multiple]")
    end
  end

  it "renders an unknown uploader without a profile link" do
    record = FactoryBot.create(:person)
    record.images.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))

    render partial: "shared/images_editor", locals: {object: record, field: :images}

    expect(rendered).to have_text("Unknown user")
    expect(rendered).not_to have_css("a[href^='/users/']")
  end
end
