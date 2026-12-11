module CommentsHelper
  def new_comment_form(record)
    {
      frame_id: dom_id(record, :comment_composer),
      form_path: comments_path,
      label: "Write a comment",
      submit_label: "Post comment",
      record:
    }
  end

  def reply_comment_form(parent_id)
    {
      frame_id: "reply_comment_#{parent_id}",
      form_path: replies_comment_path(parent_id),
      cancel_path: reply_comment_path(parent_id, cancel: "1"),
      label: "Write a reply",
      submit_label: "Post reply"
    }
  end

  def edit_comment_form(comment)
    {
      frame_id: dom_id(comment, :edit),
      form_path: comment_path(comment),
      cancel_path: edit_comment_path(comment, cancel: "1"),
      label: "Edit comment",
      submit_label: "Save changes",
      method: :patch
    }
  end
end
