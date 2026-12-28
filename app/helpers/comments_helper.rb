module CommentsHelper
  REACTION_EMOJIS = {
    "like" => "👍",
    "dislike" => "👎",
    "heart" => "❤️",
    "fire" => "🔥",
    "skull" => "💀",
    "eyes" => "👀",
    "laugh" => "😆",
    "confused" => "😕"
  }.freeze

  PROFILE_RECORD_ICONS = {
    "Movie" => "video-camera",
    "Show" => "television",
    "Season" => "television",
    "Episode" => "play",
    "Franchise" => "toolbox",
    "Person" => "person",
    "Company" => "building"
  }.freeze

  def comment_reaction_summaries(comments)
    Manage::Reactions.new(current_user).summaries_for(comments.reject(&:deleted?))
  end

  def profile_comment_record_label(record)
    case record
    when Episode
      [record.to_s, "#{record.show} · S#{record.season.number} E#{record.number}"]
    when Season
      [record.translated_name, record.show.to_s]
    when Movie, Show
      [record.to_s, [record.model_name.human, record.year].compact.join(" · ")]
    else
      [record.to_s, record.model_name.human]
    end
  end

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
