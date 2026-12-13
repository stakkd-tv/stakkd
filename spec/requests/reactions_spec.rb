require "rails_helper"

RSpec.describe "Reactions", type: :request do
  let(:user) { FactoryBot.create(:user, :confirmed) }
  let(:other_user) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: other_user, body: "Comment") }
  let(:path) { reaction_path(target_type: "comments", target_id: comment.id) }
  let(:image) do
    record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
    record.posters.attachments.last
  end

  def sign_in(account)
    allow(Current).to receive(:session).and_return(Session.new(user: account))
    allow(Current).to receive(:user).and_return(account)
  end

  shared_examples "a reaction write requiring an active user" do
    it "returns unauthorized for a signed-out reader" do
      expect { submit_request.call }.not_to change(Reaction, :count)
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns forbidden for an unconfirmed account" do
      sign_in(FactoryBot.create(:user))

      expect { submit_request.call }.not_to change(Reaction, :count)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "GET /reactions/:target_type/:target_id" do
    it "shows public reaction counts without exposing the voters" do
      comment.reactions.create!(user: other_user, kind: :heart)

      get path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("counts" => {"heart" => 1}, "selection" => nil)
    end

    it "returns the signed-in viewer's selection" do
      sign_in(user)
      comment.reactions.create!(user:, kind: :fire)

      get path

      expect(response.parsed_body).to eq("counts" => {"fire" => 1}, "selection" => "fire")
      expect(response.headers["Cache-Control"]).to include("no-store")
    end

    it "returns not found for a deleted comment or a non-gallery attachment" do
      record.comments.create!(user:, parent: comment, body: "Reply")
      comment.remove!
      user.profile_picture.attach(image.blob)

      get path
      expect(response).to have_http_status(:not_found)

      get reaction_path(target_type: "images", target_id: user.profile_picture.attachment.id)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PUT /reactions/:target_type/:target_id" do
    it_behaves_like "a reaction write requiring an active user" do
      let(:submit_request) { -> { put path, params: {kind: "like"} } }
    end

    it "notifies the comment author only on the first reaction by each user" do
      sign_in(user)
      put path, params: {kind: "heart"}

      reaction = user.reactions.find_by!(reactable: comment)
      expect(other_user.notifications.sole).to have_attributes(source: reaction, actor: user, kind: "reaction")

      expect do
        put path, params: {kind: "heart"}
        put path, params: {kind: "fire"}
        delete path
        put path, params: {kind: "heart"}
      end.not_to change(Notification, :count)

      sign_in(other_user)
      expect { put path, params: {kind: "like"} }.not_to change(Notification, :count)
    end

    it "sets and replaces only the signed-in user's reaction" do
      sign_in(user)
      comment.reactions.create!(user: other_user, kind: :like)

      put path, params: {kind: "heart", user_id: other_user.id}
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("counts" => {"heart" => 1, "like" => 1}, "selection" => "heart")

      put path, params: {kind: "fire"}
      expect(response.parsed_body).to eq("counts" => {"fire" => 1, "like" => 1}, "selection" => "fire")
    end

    it "accepts an image vote and rejects an unsupported replacement" do
      sign_in(user)
      image_path = reaction_path(target_type: "images", target_id: image.id)

      put image_path, params: {kind: "dislike"}
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("counts" => {"dislike" => 1}, "selection" => "dislike")

      put image_path, params: {kind: "heart"}
      expect(response).to have_http_status(:unprocessable_content)
      expect(image.reactions.sole.kind).to eq("dislike")
    end

    it "returns bad request when the kind is missing" do
      sign_in(user)

      put path

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe "DELETE /reactions/:target_type/:target_id" do
    it_behaves_like "a reaction write requiring an active user" do
      let(:submit_request) { -> { delete path } }
    end

    it "clears the signed-in user's image vote and returns the same summary on retry" do
      sign_in(user)
      image.reactions.create!(user:, kind: :dislike)
      image.reactions.create!(user: other_user, kind: :like)
      image_path = reaction_path(target_type: "images", target_id: image.id)

      2.times do
        delete image_path

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("counts" => {"like" => 1}, "selection" => nil)
      end
    end
  end
end
