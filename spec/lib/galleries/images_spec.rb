require "rails_helper"

RSpec.describe Galleries::Images do
  subject(:gallery) { record.image_gallery(:posters) }

  let(:record) { FactoryBot.create(:franchise) }

  def attach_image(name, field: :posters)
    File.open(Rails.root.join("spec/support/assets/300x450.png")) do |file|
      record.public_send(field).attach(io: file, filename: name, content_type: "image/png")
    end
    record.public_send(field).attachments.last
  end

  def vote(attachment, kind)
    attachment.reactions.create!(user: FactoryBot.create(:user), kind:)
  end

  describe "#ranked" do
    it "orders by approval share, then votes, then attachment ID, with unrated images below 50-percent ties" do
      tied = attach_image("tied.jpg")
      unrated = attach_image("unrated.jpg")
      disliked = attach_image("disliked.jpg")
      one_like = attach_image("one-like.jpg")
      two_likes = attach_image("two-likes.jpg")
      tied_later = attach_image("tied-later.jpg")
      other_gallery = attach_image("background.jpg", field: :backgrounds)
      vote(tied, :like)
      vote(tied, :dislike)
      vote(tied_later, :like)
      vote(tied_later, :dislike)
      vote(disliked, :dislike)
      vote(one_like, :like)
      2.times { vote(two_likes, :like) }
      vote(other_gallery, :like)

      expect(gallery.ranked).to eq([two_likes, one_like, tied, tied_later, unrated, disliked])
      expect(record.poster).to eq(two_likes)
      expect(record.background).to eq(other_gallery)
    end

    it "keeps the first attachment as the main image when all images are unrated" do
      first = attach_image("first.jpg")
      last = attach_image("last.jpg")

      expect(gallery.ranked).to eq([first, last])
      expect(record.poster).to eq(first)
    end

    it "selects the next main image after the winner is removed" do
      first = attach_image("first.jpg")
      winner = attach_image("winner.jpg")
      vote(winner, :like)
      expect(record.poster).to eq(winner)

      winner.destroy!

      expect(record.reload.poster).to eq(first)
      expect(record.poster(variant: :medium).blob).to eq(first.blob)
    end

    it "keeps the placeholder behavior for an empty gallery" do
      expect(gallery.ranked).to be_empty
      expect(record.poster).to eq("2:3.png")
      expect(record.poster(variant: :small, use_fallback: false)).to be_nil
    end
  end

  describe "#cards" do
    it "returns cards in rank order with files, uploaders, and avatars preloaded" do
      first = attach_image("first.jpg")
      winner = attach_image("winner.jpg")
      uploader = FactoryBot.create(:user)
      uploader.profile_picture.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      winner.blob.update!(uploaded_by: uploader)
      vote(winner, :like)

      cards = gallery.cards

      expect(cards).to eq([winner, first])
      expect(cards).to all(satisfy { |card| card.association(:blob).loaded? })
      winning_file, first_file = cards.map(&:blob)
      expect(winning_file.association(:uploaded_by)).to be_loaded
      expect(first_file.association(:uploaded_by)).to be_loaded
      expect(first_file.uploaded_by).to be_nil
      expect(winning_file.uploaded_by).to eq(uploader)
      expect(winning_file.uploaded_by.association(:profile_picture_attachment)).to be_loaded
      expect(winning_file.uploaded_by.profile_picture.attachment.association(:blob)).to be_loaded
    end

    it "returns no cards for an empty gallery" do
      expect(gallery.cards).to be_empty
    end

    it "shares one vote query between ranking the cards and reading their counts" do
      first = attach_image("first.jpg")
      winner = attach_image("winner.jpg")
      vote(winner, :like)
      image_gallery = gallery
      reaction_queries = []
      track_query = ->(*, payload) { reaction_queries << payload[:sql] if payload[:sql].include?('FROM "reactions"') }

      ActiveSupport::Notifications.subscribed(track_query, "sql.active_record") do
        expect(image_gallery.cards).to eq([winner, first])
        expect(image_gallery.summaries.fetch(winner).fetch(:counts)).to eq("like" => 1)
      end

      expect(reaction_queries.size).to eq(1)
    end
  end

  describe "#summaries" do
    it "returns counts and viewer selections for each gallery card" do
      first = attach_image("first.jpg")
      winner = attach_image("winner.jpg")
      viewer = vote(winner, :like).user

      expect(record.image_gallery(:posters, viewer:).summaries).to eq(
        winner => {counts: {"like" => 1}, selection: "like"},
        first => {counts: {}, selection: nil}
      )
    end
  end
end
