module Galleries
  class Images
    attr_reader :field

    def initialize(record, field, viewer: nil)
      @field = field
      @attachments = record.public_send(field).attachments.to_a
      @viewer = viewer
    end

    def ranked
      return @attachments if @attachments.size < 2

      @ranked ||= @attachments.sort_by.with_index do |attachment, index|
        counts = summaries.fetch(attachment).fetch(:counts)
        likes = counts.fetch("like", 0)
        votes = likes + counts.fetch("dislike", 0)
        # An unrated image sits at neutral approval with zero votes for the tiebreaker.
        approval = votes.zero? ? Rational(1, 2) : Rational(likes, votes)

        [-approval, -votes, attachment.id || Float::INFINITY, index]
      end
    end

    def cards
      images = ranked
      ActiveRecord::Associations::Preloader.new(
        records: images, associations: {blob: {uploaded_by: {profile_picture_attachment: :blob}}}
      ).call
      images
    end

    def summaries
      @summaries ||= Manage::Reactions.new(@viewer).summaries_for(@attachments)
    end
  end
end
