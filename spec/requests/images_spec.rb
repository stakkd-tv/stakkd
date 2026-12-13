require "rails_helper"

RSpec.describe "Images", type: :request do
  describe "POST /uploads" do
    let(:record) { FactoryBot.create(:person) }
    let(:record_id) { record.id }
    let(:record_type) { record.class.to_s }
    let(:type) { "images" }
    let(:image) { Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png") }
    let(:user) { FactoryBot.create(:user) }

    before do
      allow(Current).to receive(:session).and_return(user && Session.new(user:))
      allow(Current).to receive(:user).and_return(user)
    end

    def perform
      post upload_path, params: {record_id:, record_type:, type:, image:}
    end

    context "when the user is not signed in" do
      let(:user) { nil }

      it "requires authentication before creating a blob" do
        expect { perform }.not_to change(ActiveStorage::Blob, :count)
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "when the record_id is not present" do
      let(:record_id) { "" }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Record ID is not present"
      end
    end

    context "when the record_type is invalid" do
      let(:record_type) { "BogusClass" }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Invalid record type"
      end
    end

    context "when the type is invalid" do
      let(:type) { "invalid_bogus_type" }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Invalid type"
      end
    end

    context "when the record type is not an uploadable catalog model" do
      let(:record_type) { "User" }

      it "rejects the model before creating a blob" do
        expect { perform }.not_to change(ActiveStorage::Blob, :count)
        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["message"]).to eq "Invalid record type"
      end
    end

    context "when the type names a writable attribute" do
      let(:type) { "alias" }

      it "only permits image galleries" do
        perform
        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["message"]).to eq "Invalid type"
      end
    end

    context "when the type names a video gallery" do
      let(:record) { FactoryBot.create(:movie) }
      let(:type) { "videos" }

      it "rejects non-image galleries" do
        perform
        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["message"]).to eq "Invalid type"
      end
    end

    context "when the image is not present" do
      let(:image) { nil }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "No image supplied"
      end
    end

    context "when the image param is not a file" do
      let(:image) { "invalid" }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Not a valid file"
      end
    end

    context "when the uploaded file is not a valid image" do
      let(:image) { Rack::Test::UploadedFile.new("spec/requests/images_spec.rb", "text/plain") }

      it "renders a json error" do
        perform
        expect(response.status).to eq 400
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Invalid content type"
      end
    end

    context "when the upload fails" do
      let(:image) { Rack::Test::UploadedFile.new("spec/support/assets/299x449.png", "image/png") }

      it "renders a json error" do
        perform
        expect(response.status).to eq 422
        json = JSON.parse(response.body)
        expect(json["message"]).to eq "Width must be between 300px and 2000px, Height must be between 450px and 3000px"
      end
    end

    context "when the upload succeeds" do
      let(:user) { FactoryBot.create(:user, :confirmed) }

      it "renders json with the image url" do
        perform
        expect(response.status).to eq 200
        json = JSON.parse(response.body)
        expect(json["image"]).to match(/.*\/300x450.png/)
      end

      it "attaches the image" do
        perform
        expect(record.images.count).to eq 1
      end

      it "attributes the blob to the signed-in user and returns the complete card" do
        other_user = FactoryBot.create(:user)
        post upload_path, params: {record_id:, record_type:, type:, image:, uploaded_by_id: other_user.id}

        expect(record.images.first.blob.uploaded_by).to eq user
        card = Nokogiri::HTML.fragment(response.parsed_body.fetch("html"))
        expect(card.at_css("a[href='#{user_path(user)}']").text).to eq user.username
        expect(card.css("button[aria-label='Report — coming soon'][disabled]").count).to eq 1
        expect(card.css("[data-image-vote-count]").map(&:text)).to eq(["0", "0"])
        attachment_id = record.images.first.id.to_s
        expect(card.at_css("article")["data-image-attachment-id"]).to eq(attachment_id)
        expect(card.at_css("time")["datetime"]).to eq record.images.first.blob.created_at.iso8601
      end
    end
  end
end
