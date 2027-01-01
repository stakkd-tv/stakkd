module Commentable
  extend ActiveSupport::Concern

  included do
    has_many :comments, as: :record, inverse_of: :record

    before_destroy :remove_discussion, prepend: true
  end

  def discussion_comments
    comments.top_level.with_thread_context.paginate(page: 1, per_page: Comment::PER_PAGE)
  end

  private

  def remove_discussion
    self.class.where(id:).lock.pick(:id)
    discussion = Comment.where(record: self)
    comment_ids = discussion.pluck(:id)
    # Delete the whole discussion at once. Deleting comments one at a time could
    # try to remove a parent while a reply still points to it.
    discussion.delete_all
    Reaction.where(reactable_type: "Comment", reactable_id: comment_ids).delete_all
    Report.where(reportable_type: "Comment", reportable_id: comment_ids).delete_all
  end
end
