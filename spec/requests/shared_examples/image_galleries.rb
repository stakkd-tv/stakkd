RSpec.shared_examples "a ranked image gallery" do |factory, field|
  let(:record) do
    FactoryBot.create(factory, field => [
      Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"),
      Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")
    ])
  end
  let(:older) { record.public_send(field).attachments.order(:id).first }
  let(:winner) { record.public_send(field).attachments.order(:id).last }
  let(:voter) { FactoryBot.create(:user, :confirmed) }

  before do
    winner.reactions.create!(user: voter, kind: :like)
    older.reactions.create!(user: voter, kind: :dislike)
  end

  it "renders the shared cards in vote order with public counts" do
    get gallery_path

    expect(response).to have_http_status(:ok)
    assert_select "[data-controller=image-gallery] > article" do |cards|
      expect(cards.map { |card| card["data-image-attachment-id"] }).to eq([winner.id.to_s, older.id.to_s])
    end
    assert_select "article[data-image-attachment-id=?]", winner.id do
      assert_select "img[src*='300x450.png']"
      assert_select "button[data-image-vote=like][disabled] [data-image-vote-count]", text: "1"
      assert_select "button[data-image-vote=dislike][disabled] [data-image-vote-count]", text: "0"
      assert_select "span", text: "Unknown user"
    end
    assert_select "article[data-image-attachment-id=?]", older.id do
      assert_select "button[data-image-vote=like][disabled] [data-image-vote-count]", text: "0"
      assert_select "button[data-image-vote=dislike][disabled] [data-image-vote-count]", text: "1"
    end
  end

  it "enables voting and shows the active user's selection" do
    post session_path, params: {email_address: voter.email_address, password: voter.password}
    winner.blob.update!(uploaded_by: voter)

    get gallery_path

    expect(response).to have_http_status(:ok)
    assert_select "article[data-image-attachment-id=?]", winner.id do
      assert_select "a[href=?]", user_path(voter), text: voter.username
      assert_select "button[data-image-vote=like][aria-pressed=true]:not([disabled])"
      assert_select "button[data-image-vote=dislike][aria-pressed=false]:not([disabled])"
    end
    assert_select "article[data-image-attachment-id=?] button[data-image-vote=dislike][aria-pressed=true]:not([disabled])", older.id
  end
end
