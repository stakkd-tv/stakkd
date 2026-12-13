class Reaction < ApplicationRecord
  KINDS = %w[like dislike heart fire skull eyes laugh confused].freeze
  IMAGE_KINDS = %w[like dislike].freeze
  TARGETS = {"comments" => "Comment", "images" => "ActiveStorage::Attachment"}.freeze

  # Associations
  belongs_to :user
  belongs_to :reactable, polymorphic: true, optional: true

  # Validations
  validates :user_id, uniqueness: {scope: [:reactable_type, :reactable_id]}
  validates :reactable_type, inclusion: {in: TARGETS.values}
  validates :kind, inclusion: {in: KINDS}
  validate :validate_target

  # Callbacks
  before_save :lock_target

  def self.eligible_target?(target)
    case target
    when Comment then !target.deleted?
    when ActiveStorage::Attachment then target.gallery_image?
    else false
    end
  end

  private

  def validate_target
    return unless TARGETS.value?(reactable_type)

    target = reactable
    if target.nil?
      errors.add(:reactable, :required)
    elsif !self.class.eligible_target?(target)
      errors.add(:reactable, :invalid)
    end

    if target.is_a?(ActiveStorage::Attachment) && !IMAGE_KINDS.include?(kind)
      errors.add(:kind, :inclusion)
    end
  end

  def lock_target
    # Lock the user first, in the same order as account deletion.
    # Lock and recheck the target before saving so a concurrent deletion cannot
    # leave a reaction on a missing image, missing comment, or deleted placeholder.
    actor_exists = User.where(id: user_id).lock("FOR KEY SHARE").pick(:id)
    target_scope = reactable.class.where(id: reactable_id)
    target_scope = target_scope.where(deleted_at: nil) if reactable.is_a?(Comment)
    return if actor_exists && target_scope.lock.pick(:id)

    errors.add(actor_exists ? :reactable : :user, :invalid)
    throw :abort
  end
end
