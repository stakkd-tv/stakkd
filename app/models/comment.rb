class Comment < ApplicationRecord
  include Reportable

  RECORD_TYPES = %w[Movie Show Season Episode Franchise Person Company].freeze
  MAX_BODY_LENGTH = 10_000
  PER_PAGE = 20

  # Associations
  belongs_to :record, polymorphic: true
  belongs_to :user, optional: true
  belongs_to :parent, class_name: "Comment", optional: true, inverse_of: :replies
  has_many :replies, class_name: "Comment", foreign_key: :parent_id, inverse_of: :parent
  has_many :reactions, as: :reactable

  # Validations
  validates :record_type, inclusion: {in: RECORD_TYPES}
  validates :user_id, presence: true, unless: :deleted?
  validates :body, presence: true, length: {maximum: MAX_BODY_LENGTH}, unless: :deleted?
  validates :body, absence: true, if: :deleted?
  validate :validate_parent, on: :create

  # Callbacks
  before_create :lock_discussion_for_creation
  after_destroy :remove_reactions

  attr_readonly :record_type, :record_id, :parent_id, :user_id, :deleted_at

  scope :top_level, -> { where(parent_id: nil).order(created_at: :desc, id: :desc) }
  scope :with_thread_context, -> {
    includes(user: {profile_picture_attachment: :blob}, parent: :user).select("comments.*",
      "EXISTS (SELECT 1 FROM comments replies WHERE replies.parent_id = comments.id) AS has_replies")
  }

  def has_replies? = self[:has_replies]

  def deleted? = deleted_at.present?

  def edited? = !deleted? && updated_at > created_at

  def mentions
    usernames = MarkdownMentions.usernames(body)
    return [] if usernames.empty?

    users_by_username = User.where("LOWER(username) IN (?)", usernames).index_by { |user| user.username.downcase }
    usernames.filter_map { |username| users_by_username[username] }
  end

  def remove!(forget_author: false)
    removed = []
    self.class.transaction do
      # All changes to the thread structure take the same catalogue record lock.
      next unless lock_discussion

      comment = self.class.find_by(id:)
      next unless comment

      if comment.replies.exists?
        attributes = {body: nil, deleted_at: comment.deleted_at || Time.current}
        attributes[:user_id] = nil if forget_author
        self.class.where(id:).update_all(attributes)
        remove_reactions
        resolve_open_reports(attributes.fetch(:deleted_at))
      else
        removed << comment.destroy!
        prune_deleted_ancestors(comment.parent_id, removed)
      end
    end
    removed
  end

  private

  def resolve_open_reports(deleted_at)
    reports.where(status: "open").update_all(
      status: "resolved", automatically_resolved: true, reviewed_at: deleted_at, updated_at: deleted_at
    )
  end

  def remove_reactions
    Reaction.where(reactable: self).delete_all
  end

  def lock_discussion
    return unless RECORD_TYPES.include?(record_type)
    record_type.constantize.where(id: record_id).lock.pick(:id)
  end

  def lock_discussion_for_creation
    # Account cleanup takes the user lock before taking any discussion locks.
    errors.add(:user, :required) unless User.where(id: user_id).lock("FOR KEY SHARE").pick(:id)
    errors.add(:record, :required) unless lock_discussion
    # The validation before the lock may have cached the parent's old state.
    self.class.uncached { validate_parent }
    throw :abort if errors.any?
  end

  def validate_parent
    return if parent_id.nil?

    parent = self.class.find_by(id: parent_id, record_type:, record_id:)
    if parent.nil?
      errors.add(:parent, "must belong to the same discussion")
    elsif parent.deleted?
      errors.add(:parent, "has been deleted")
    end
  end

  def prune_deleted_ancestors(ancestor_id, removed)
    while ancestor_id
      ancestor = self.class.find_by(id: ancestor_id)
      break unless ancestor&.deleted? && !ancestor.replies.exists?

      ancestor_id = ancestor.parent_id
      removed << ancestor.destroy!
    end
  end
end
