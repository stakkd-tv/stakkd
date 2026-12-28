require "rails_helper"

RSpec.describe "shared/_images_editor", type: :view do
  before { def view.current_user = nil }

  [[:person, :images, "aspect-2/3"], [:movie, :posters, "aspect-2/3"], [:movie, :backgrounds, "aspect-video"], [:company, :logos, "aspect-square"]].each do |factory, field, aspect|
    it "renders #{field} with attribution, profile links and read-only vote counts" do
      user = FactoryBot.create(:user)
      record = FactoryBot.create(factory)
      record.public_send(field).attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      record.public_send(field).first.blob.update!(uploaded_by: user)

      render partial: "shared/images_editor", locals: {object: record, field:}

      expect(rendered).to have_link(user.username, href: user_path(user))
      expect(rendered).to have_css("article [class~='#{aspect}']")
      expect(rendered).to have_css("button[data-image-vote=like][disabled] [data-image-vote-count]", text: "0")
      expect(rendered).to have_css("button[data-image-vote=dislike][disabled] [data-image-vote-count]", text: "0")
      expect(rendered).to have_css("button[aria-label='Report — coming soon'][disabled] i.ph.ph-flag")
      expect(rendered).to have_css("[data-uploads-target='input'][multiple]")
      assert_select "[data-uploads-target=template]" do
        assert_select "i.loading.ph-fill.ph-spinner-gap.animate-spin"
        assert_select "i.success-icon.ph-fill.ph-check-square"
        assert_select "i.error-icon.ph-fill.ph-x-square"
      end
    end
  end

  it "renders an unknown uploader without a profile link" do
    record = FactoryBot.create(:person)
    record.images.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))

    render partial: "shared/images_editor", locals: {object: record, field: :images}

    expect(rendered).to have_text("Unknown user")
    assert_select "article i.ph-fill.ph-user"
    expect(rendered).not_to have_css("a[href^='/users/']")
  end
end
