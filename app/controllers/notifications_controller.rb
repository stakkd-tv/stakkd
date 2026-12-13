class NotificationsController < ApplicationController
  PER_PAGE = 20

  before_action :require_authentication

  def index
    # Reject unsupported formats before marking notifications as read. Implicit rendering checks the format after the action runs.
    respond_to { |format| format.html }

    @notifications = current_user.notifications.order(created_at: :desc, id: :desc)
      .preload(:source, actor: {profile_picture_attachment: :blob}).paginate(page: params[:page], per_page: PER_PAGE)
    comment_ids = @notifications.filter_map do |notification|
      case (source = notification.source)
      when Comment then source.id
      when Reaction then source.reactable_id if source.reactable_type == Comment.polymorphic_name
      end
    end
    @discussion_comments = Comment.where(id: comment_ids, deleted_at: nil)
      .preload(record: [:season, :show]).index_by(&:id)
    mark_displayed_notifications_read if request.get? && !prefetch?
    no_store
  rescue WillPaginate::InvalidPage
    head :bad_request
  end

  private

  def mark_displayed_notifications_read
    unread_ids = @notifications.filter_map { |notification| notification.id if notification.read_at.nil? }
    return if unread_ids.empty?

    # Update the database directly so rendering can still use each row's original read_at.
    current_user.notifications.where(id: unread_ids, read_at: nil).update_all(read_at: Time.current)
  end

  def prefetch?
    %w[Sec-Purpose X-Sec-Purpose Purpose].any? { |header| request.headers[header].to_s.include?("prefetch") }
  end
end
