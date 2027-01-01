class Report < ApplicationRecord
  CONTENT_TYPES = %w[Movie Show Season Episode Person Company Franchise].freeze
  TARGET_TYPES = (CONTENT_TYPES + %w[Comment ActiveStorage::Attachment]).freeze
  REASONS = {
    content: %w[incorrect_information duplicate_record missing_information inappropriate_content spam_or_vandalism other].freeze,
    image: %w[incorrect_image duplicate_image poor_quality inappropriate_content copyright_infringement other].freeze,
    comment: %w[spam_or_advertising harassment_or_bullying hate_speech inappropriate_content unmarked_spoilers other].freeze
  }.freeze
  STATUSES = %w[open resolved dismissed].freeze

  belongs_to :reportable, polymorphic: true, optional: true
  belongs_to :reporter, class_name: "User", optional: true
  belongs_to :reviewer, class_name: "User", optional: true

  attr_readonly :reportable_type, :reportable_id, :reporter_id, :reason, :context

  validates :reportable_type, inclusion: {in: TARGET_TYPES}
  validates :status, inclusion: {in: STATUSES}
  validates :reason, inclusion: {in: ->(report) { REASONS.fetch(report.category, []) }}
  validates :reporter_id, uniqueness: {
    scope: [:reportable_type, :reportable_id, :reason],
    conditions: -> { where(status: "open") }
  }, if: -> { status == "open" && reporter_id.present? }
  validate :validate_submission, on: :create
  validate :validate_review

  def category
    case reportable_type
    when *CONTENT_TYPES then :content
    when "ActiveStorage::Attachment" then :image
    when "Comment" then :comment
    end
  end

  private

  def validate_submission
    errors.add(:reporter, :invalid) unless reporter&.persisted? && reporter.active?
    return unless TARGET_TYPES.include?(reportable_type)

    target = reportable
    unless target&.persisted? && eligible_target?(target)
      errors.add(:reportable, :invalid)
    end
  end

  def eligible_target?(target)
    case target
    when Comment then !target.deleted?
    when ActiveStorage::Attachment then target.gallery_image?
    else true
    end
  end

  def validate_review
    if status == "open"
      errors.add(:reviewed_at, :invalid) if reviewed_at || reviewer_id || !internal_note.nil?
    elsif reviewed_at.nil?
      errors.add(:reviewed_at, :blank)
    end

    if automatically_resolved?
      errors.add(:automatically_resolved, :invalid) unless status == "resolved" && reviewer_id.nil?
    elsif status != "open" && (new_record? || status_changed?) && reviewer_id.nil?
      errors.add(:reviewer, :required)
    end
  end
end
