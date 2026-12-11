module Commentable
  extend ActiveSupport::Concern

  included do
    has_many :comments, as: :record, inverse_of: :record

    before_destroy :remove_discussion, prepend: true
  end

  private

  def remove_discussion
    self.class.where(id:).lock.pick(:id)
    Comment.where(record: self).delete_all
  end
end
