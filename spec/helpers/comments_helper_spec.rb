require "rails_helper"

RSpec.describe CommentsHelper, type: :helper do
  describe "#new_comment_form" do
    it "builds a composer for the record's discussion" do
      record = FactoryBot.build_stubbed(:movie)

      expect(helper.new_comment_form(record)).to eq(
        frame_id: "comment_composer_movie_#{record.id}",
        form_path: comments_path,
        label: "Write a comment",
        submit_label: "Post comment",
        record:
      )
    end
  end

  describe "#reply_comment_form" do
    it "targets the parent comment's reply endpoint and frame" do
      expect(helper.reply_comment_form(42)).to eq(
        frame_id: "reply_comment_42",
        form_path: replies_comment_path(42),
        cancel_path: reply_comment_path(42, cancel: "1"),
        label: "Write a reply",
        submit_label: "Post reply"
      )
    end
  end

  describe "#edit_comment_form" do
    it "patches the existing comment and cancels in the same frame" do
      comment = Comment.instantiate("id" => 42)

      expect(helper.edit_comment_form(comment)).to eq(
        frame_id: "edit_comment_42",
        form_path: comment_path(comment),
        cancel_path: edit_comment_path(comment, cancel: "1"),
        label: "Edit comment",
        submit_label: "Save changes",
        method: :patch
      )
    end
  end
end
