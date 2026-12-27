class User < ApplicationRecord
  # It makes sense to disable strict loading for users because
  # at request time we don't actually know what associations
  # we'll need to load.
  self.strict_loading_by_default = false

  include Searchable

  USERNAME_EXCLUSIONS = ["me", "admin"].freeze

  searchable do
    attributes :username

    set_schema [
      {"name" => "username", "type" => "string"}
    ]
  end

  has_secure_password

  # Associations
  belongs_to :banned_by, class_name: "User", optional: true
  has_many :sessions, dependent: :destroy
  has_many :confirmation_tokens, dependent: :destroy
  has_many :collection_items, dependent: :destroy
  has_many :collection_formats, dependent: :destroy
  has_many :history_items, dependent: :delete_all
  has_many :stacks, dependent: :destroy
  has_many :ratings, dependent: :delete_all
  has_many :uploaded_images, class_name: "ActiveStorage::Blob", foreign_key: :uploaded_by_id, inverse_of: :uploaded_by, dependent: :nullify
  has_many :reactions, dependent: :delete_all
  has_many :notifications, foreign_key: :recipient_id, inverse_of: :recipient, dependent: :delete_all
  has_many :comments
  has_one :admin_access, dependent: :destroy
  has_one :watchlist, -> { where(type: "watchlist") }, class_name: "Stack"
  has_one_attached :profile_picture
  has_one_attached :background

  # Validations
  validates_presence_of :username
  validates_presence_of :ban_reason, if: :banned_at?
  validates_uniqueness_of :email_address
  # User CRXSSED is the same as the user crxssed
  validates_uniqueness_of :username, case_sensitive: false
  validates :username, format: {
    with: /\A[a-zA-Z0-9_]+\z/,
    message: "can only contain letters, numbers, and underscores"
  }
  validates :email_address, format: {with: URI::MailTo::EMAIL_REGEXP}
  validate :username_exclusions

  # Callbacks
  before_destroy :request_popularity_recalculation, prepend: true
  before_destroy :remove_authored_comments
  before_validation :normalize_email
  after_create :create_watchlist

  # Scopes
  scope :confirmed, -> { where.not(confirmed_at: nil) }
  scope :stale, -> { where(confirmed_at: nil, created_at: ..30.days.ago) }
  scope :needing_confirmation_reminder, -> { where(confirmation_reminder_sent_at: nil, confirmed_at: nil, created_at: 29.days.ago..20.days.ago) }

  def self.from_username(username)
    username = username.to_s.downcase
    User.where("LOWER(username) = ?", username).first
  end

  def to_s = username

  def slug = to_param

  def to_param = username

  def avatar(use_fallback: true)
    fallback = use_fallback ? "user.png" : nil
    profile_picture.attached? ? profile_picture : fallback
  end

  def hero = background.attached? ? background : "16:9.png"

  def admin? = admin_access.present? && admin_access.persisted?

  def permitted?(permission) = admin? && admin_access.permitted?(permission)

  def promote_to_admin!(permissions: [])
    with_lock do
      access = admin_access || AdminAccess.new(user_id: id)
      access.grant!(*permissions)
      reload_admin_access
    end
  end

  def demote_from_admin!
    with_lock do
      admin_access&.destroy!
      reset_admin_access
    end
  end

  def confirmed? = confirmed_at.present?

  def ban!(reason:, banned_by: nil)
    update(banned_at: Time.current, ban_reason: reason, banned_by:)
  end

  def banned? = banned_at.present?

  def active? = !banned? && confirmed?

  def watchlist!
    watchlist || create_watchlist
  end

  def watchlisted?(item)
    watchlisted_items_from([item]).include?(item)
  end

  def watchlisted_items_from(items)
    return Set.new unless items.any?
    watchlist!.stack_items
      .includes(:item)
      .where(item: items)
      .map(&:item)
      .to_set
  end

  private

  def request_popularity_recalculation
    # Wait for any activity write to finish before finding the movies this account affected.
    # Keep new writes waiting until the account and its contributions are deleted.
    User.lock.where(id:).pick(:id)
    Popularity.request_recalculation_for_contributions(PopularityContribution.where(user_id: id))
  end

  def remove_authored_comments
    comments.find_each(cursor: [:record_type, :record_id, :id]) do |comment|
      comment.remove!(forget_author: true)
    end
  end

  def username_exclusions
    return unless username.present? # Username presence is validated anyway
    if USERNAME_EXCLUSIONS.include?(username.downcase)
      errors.add(:username, "cannot be one of #{USERNAME_EXCLUSIONS.join(", ")}")
    end
  end

  def normalize_email
    self.email_address = email_address.to_s.strip.downcase
  end

  def create_watchlist
    stacks.create!(name: "Watchlist", type: "watchlist", sorting_method: "position", sorting_direction: "asc")
  end
end
