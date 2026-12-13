require "rails_helper"

RSpec.describe CommentsHelper, type: :helper do
  describe "#comment_reaction_summaries" do
    let(:record) { FactoryBot.create(:franchise) }
    let(:author) { FactoryBot.create(:user, :confirmed) }
    let(:viewer) { FactoryBot.create(:user, :confirmed) }
    let(:comment) { record.comments.create!(user: author, body: "A comment") }

    before { def helper.current_user = nil }

    it "returns counts and the current user's selection for live comments and replies" do
      allow(helper).to receive(:current_user).and_return(viewer)
      reply = record.comments.create!(user: author, parent: comment, body: "A reply")
      placeholder = record.comments.create!(user: author, body: "A deleted comment")
      record.comments.create!(user: author, parent: placeholder, body: "A surviving reply")
      placeholder.remove!
      comment.reactions.create!(user: author, kind: :like)
      comment.reactions.create!(user: viewer, kind: :heart)

      expect(helper.comment_reaction_summaries([comment, reply, placeholder.reload])).to eq(
        comment => {counts: {"like" => 1, "heart" => 1}, selection: "heart"},
        reply => {counts: {}, selection: nil}
      )
    end

    it "returns counts without a selection for signed-out readers" do
      comment.reactions.create!(user: author, kind: :like)

      expect(helper.comment_reaction_summaries([comment])).to eq(
        comment => {counts: {"like" => 1}, selection: nil}
      )
    end

    it "returns an empty result for an empty comment list" do
      expect(helper.comment_reaction_summaries([])).to eq({})
    end
  end

  describe "#profile_comment_record_label" do
    let(:show) { FactoryBot.build_stubbed(:show, translated_title: "The Bear", premiere_date: Date.new(2022, 6, 23)) }
    let(:season) { FactoryBot.build_stubbed(:season, show:, number: 2, translated_name: "Season 2") }

    it "includes the show and episode numbers for an episode" do
      episode = FactoryBot.build_stubbed(:episode, season:, number: 7, translated_name: "Forks")
      allow(episode).to receive(:show).and_return(show)

      expect(helper.profile_comment_record_label(episode)).to eq(["Forks", "The Bear · S2 E7"])
    end

    it "includes the show title for a season" do
      expect(helper.profile_comment_record_label(season)).to eq(["Season 2", "The Bear"])
    end

    it "includes the year for a movie or show when available" do
      movie = FactoryBot.build_stubbed(:movie, translated_title: "Arrival", release_date: Date.new(2016, 11, 11))

      expect(helper.profile_comment_record_label(movie)).to eq(["Arrival", "Movie · 2016"])
      expect(helper.profile_comment_record_label(show)).to eq(["The Bear", "Show · 2022"])
    end

    it "shows only the type when the year is missing" do
      movie = FactoryBot.build_stubbed(:movie, translated_title: "Arrival", release_date: nil)

      expect(helper.profile_comment_record_label(movie)).to eq(["Arrival", "Movie"])
    end

    it "uses the plain record type for other records" do
      company = FactoryBot.build_stubbed(:company, name: "Studio Ghibli")

      expect(helper.profile_comment_record_label(company)).to eq(["Studio Ghibli", "Company"])
    end
  end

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
