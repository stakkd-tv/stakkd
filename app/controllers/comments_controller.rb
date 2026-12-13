class CommentsController < ApplicationController
  before_action :require_active_user, only: [:new_reply, :create, :edit, :update, :destroy]

  def index
    record = find_record(params)
    comments = record.comments.top_level
    render_page(comments, helpers.dom_id(record, :comments)) do |page|
      comments_path(record_type: record.class.polymorphic_name, record_id: record.id, page:)
    end
  end

  def replies
    parent = Comment.find(params.expect(:id))
    render_page(replies_for(parent), helpers.dom_id(parent, :replies), parent:) do |page|
      replies_comment_path(parent, page:)
    end
  end

  def new
    render_composer(Comment.new, helpers.new_comment_form(find_record(params)))
  end

  def new_reply
    parent = Comment.where(deleted_at: nil).find(params.expect(:id))
    render_editable_frame(Comment.new, helpers.reply_comment_form(parent.id))
  end

  def create
    attributes = params.expect(comment: [:body, :record_type, :record_id])
    parent_id = request.path_parameters[:id]
    parent = Comment.find(parent_id) if parent_id
    record = find_record(parent || attributes)
    form = parent ? helpers.reply_comment_form(parent.id) : helpers.new_comment_form(record)
    comment = record.comments.build(parent:, user: current_user, body: attributes[:body])

    saved = Comment.transaction do
      next false unless comment.save

      Notifications.comment_posted(comment)
      true
    end

    if saved
      respond_to do |format|
        format.html { render_composer(Comment.new, form) }
        format.turbo_stream do
          first_replies = replies_for(parent).with_thread_context.paginate(page: 1, per_page: Comment::PER_PAGE) if parent
          render :create, locals: {comment: Comment.with_thread_context.find(comment.id), record:, parent:, form:, first_replies:}
        end
      end
    else
      render_composer(comment, form, status: :unprocessable_content)
    end
  end

  def edit
    comment = owned_comments.find(params.expect(:id))
    render_editable_frame(comment, helpers.edit_comment_form(comment))
  end

  def update
    Comment.transaction do
      # Lock the live row so an edit cannot overwrite a concurrent deletion.
      comment = owned_comments.lock.find(params.expect(:id))
      form = helpers.edit_comment_form(comment)
      previous_mentions = comment.mentions
      if comment.update(params.expect(comment: [:body]))
        Notifications.notify_mentions(comment, previous_mentions:)
        respond_to do |format|
          format.html { render_saved_comment(comment, form) }
          format.turbo_stream { render :update, locals: {comment: Comment.with_thread_context.find(comment.id)} }
        end
      else
        render_composer(comment, form, status: :unprocessable_content)
      end
    end
  end

  def destroy
    comment = owned_comments.find(params.expect(:id))
    removed = comment.remove!
    respond_to do |format|
      format.html { head :no_content }
      format.turbo_stream do
        remaining = Comment.with_thread_context.find_by(id: comment.id) if removed.empty?
        parent = Comment.with_thread_context.find_by(id: removed.last.parent_id) if removed.last&.parent_id
        render :destroy, locals: {comment: remaining, removed:, parent:}
      end
    end
  end

  private

  def owned_comments
    current_user.comments.where(deleted_at: nil)
  end

  def find_record(attributes)
    type = attributes[:record_type]
    id = attributes[:record_id].to_s
    unless Comment::RECORD_TYPES.include?(type) && /\A[1-9][0-9]*\z/.match?(id)
      raise ActiveRecord::RecordNotFound
    end

    type.constantize.find(id)
  end

  def replies_for(parent) = parent.replies.order(:created_at, :id)

  def render_page(scope, list_id, parent: nil)
    comments = scope.with_thread_context.paginate(page: params[:page], per_page: Comment::PER_PAGE)
    next_page = comments.next_page
    locals = {
      comments:,
      list_id:,
      load_more_id: "load_more_#{list_id}",
      next_path: (yield(next_page) if next_page)
    }

    respond_to do |format|
      format.html do
        if parent
          render partial: "comments/reply_page", locals: locals.merge(parent:)
        else
          render partial: "comments/page", locals:
        end
      end
      format.turbo_stream { render :page, locals: locals.merge(parent:) }
    end
  rescue WillPaginate::InvalidPage
    head :bad_request
  end

  def render_editable_frame(comment, form)
    if params[:cancel] == "1"
      render html: helpers.turbo_frame_tag(form.fetch(:frame_id)), layout: false
    else
      render_composer(comment, form)
    end
  end

  def render_composer(comment, form, status: :ok)
    render partial: "comments/composer", formats: [:html], status:, locals: form.merge(comment:)
  end

  def render_saved_comment(comment, form)
    render html: helpers.turbo_frame_tag(form.fetch(:frame_id)) {
      render_to_string(partial: "comments/body", formats: [:html], locals: {comment:})
    }, layout: false
  end
end
