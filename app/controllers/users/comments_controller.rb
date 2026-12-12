class Users::CommentsController < Users::BaseController
  def index
    @comments = @user.comments.top_level.where(deleted_at: nil)
      .preload(record: [:season, :show])
      .paginate(page: params[:page], per_page: Comment::PER_PAGE)

    respond_to do |format|
      format.html
      format.turbo_stream
    end
  end
end
