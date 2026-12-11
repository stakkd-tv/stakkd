class CommentsController < ApplicationController
  PAGE_SIZE = 20

  before_action :require_active_user, only: [:new_reply, :create, :edit, :update, :destroy]

  def index
    record = find_record(params)
    comments = record.comments.where(parent_id: nil).order(created_at: :desc, id: :desc)
    render_page(comments, helpers.dom_id(record, :comments)) do |page|
      comments_path(record_type: record.class.polymorphic_name, record_id: record.id, page:)
    end
  end

  def replies
    parent = Comment.find(params.expect(:id))
    render_page(parent.replies.order(:created_at, :id), helpers.dom_id(parent, :replies)) do |page|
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

    if comment.save
      render_composer(Comment.new, form)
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
      if comment.update(params.expect(comment: [:body]))
        render_saved_comment(comment, form)
      else
        render_composer(comment, form, status: :unprocessable_content)
      end
    end
  end

  def destroy
    owned_comments.find(params.expect(:id)).remove!
    head :no_content
  end

  private

  def require_active_user
    if current_user.nil?
      head :unauthorized
    elsif !current_user.active?
      head :forbidden
    end
  end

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

  def render_page(scope, list_id)
    comments = scope.paginate(page: params[:page], per_page: PAGE_SIZE)
    next_page = comments.next_page
    locals = {
      comments:,
      list_id:,
      load_more_id: "load_more_#{list_id}",
      next_path: (yield(next_page) if next_page)
    }

    respond_to do |format|
      format.html { render partial: "comments/page", locals: }
      format.turbo_stream { render :page, locals: }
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
