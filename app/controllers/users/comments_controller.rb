class Users::CommentsController < Users::BaseController
  def index
    @comments = @user.comments.top_level.where(deleted_at: nil)
      .limit(Comment::PER_PAGE).preload(record: [:season, :show]).select(&:record)
  end
end
