class CommentsController < ApplicationController
  PAGE_SIZE = 20

  before_action :require_active_user, only: [:create, :update, :destroy]
  before_action :set_parent, only: [:create, :replies]

  def index
    record = find_record(params)
    comments = record.comments.where(parent_id: nil).order(created_at: :desc, id: :desc)
    render_page(comments)
  end

  def replies
    replies = @parent.replies.order(:created_at, :id)
    render_page(replies)
  end

  def create
    attributes = params.expect(comment: [:body, :record_type, :record_id])

    if @parent && conflicting_record?(attributes)
      return render json: {errors: ["Reply must belong to the same discussion"]}, status: :unprocessable_content
    end

    record = find_record(@parent || attributes)
    comment = record.comments.build(body: attributes[:body], parent: @parent, user: current_user)
    if comment.save
      render json: comment, only: response_fields, status: :created
    else
      render_errors(comment)
    end
  end

  def update
    Comment.transaction do
      # Lock the live row so an edit cannot overwrite a concurrent deletion.
      comment = owned_comments.lock.find(params.expect(:id))
      if comment.update(params.expect(comment: [:body]))
        render json: comment, only: response_fields
      else
        render_errors(comment)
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

  def set_parent
    id = request.path_parameters[:id]
    @parent = Comment.find(id) if id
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

  def conflicting_record?(attributes)
    (attributes.key?(:record_type) && attributes[:record_type] != @parent.record_type) ||
      (attributes.key?(:record_id) && attributes[:record_id].to_s != @parent.record_id.to_s)
  end

  def render_page(scope)
    comments = scope.paginate(page: params[:page], per_page: PAGE_SIZE)
    render json: {comments: comments.as_json(only: response_fields), next_page: comments.next_page}
  rescue WillPaginate::InvalidPage
    render json: {errors: ["Invalid comment page"]}, status: :bad_request
  end

  def response_fields
    [:id, :record_type, :record_id, :parent_id, :user_id, :body, :deleted_at, :created_at, :updated_at]
  end

  def render_errors(comment)
    render json: {errors: comment.errors.full_messages}, status: :unprocessable_content
  end
end
