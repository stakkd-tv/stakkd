RSpec.shared_examples "a record discussion in the browser" do |factory|
  let(:discussed_record) { FactoryBot.create(factory) }
  let(:discussion_key) { "#{discussed_record.model_name.param_key}_#{discussed_record.id}" }
  let(:author) { FactoryBot.create(:user, :confirmed) }

  scenario "Shows the sign-in prompt on the record page for guests" do
    visit discussion_path

    within("section[aria-labelledby='comments']") do
      expect(page).to have_link("Log in", href: new_session_path)
      expect(page).not_to have_css(".CodeMirror")
    end
  end

  scenario "Uses the compact Markdown toolbar and posts through its Turbo Frame" do
    sign_in(author)
    visit discussion_path

    within(".comment-markdown-editor .editor-toolbar") do
      %w[bold italic spoiler quote unordered-list ordered-list link preview].each do |tool|
        expect(page).to have_css("button.#{tool}")
      end
      %w[heading check-list image guide].each do |tool|
        expect(page).not_to have_css("button.#{tool}")
      end
    end

    find(".CodeMirror").click
    page.send_keys("**A comment**")
    within(".comment-markdown-editor .editor-statusbar") do
      expect(page).to have_css(".lines", text: /1/)
      expect(page).to have_css(".words", text: /2/)
      expect(page).to have_css(".cursor")
    end
    find(".editor-toolbar .preview").click
    expect(page).to have_css(".editor-preview-active strong", text: "A comment")
    # Posting directly from preview also submits the current Markdown source.
    click_button "Post comment"

    within("#comments_#{discussion_key} article") do
      expect(page).to have_css("img.comment-avatar[src*='user']")
      expect(page).to have_css(".comment-body.bg-background-darker.px-4.py-3", text: "A comment")
    end
    expect(page).to have_css(".editor-toolbar .preview:not(.active)")
    expect(page).to have_current_path(discussion_path)
    expect(discussed_record.comments.pluck(:body)).to eq(["**A comment**"])
    expect(find("textarea[name='comment[body]']", visible: :all).value).to eq("")
  end

  scenario "Loads nested replies and edits and deletes them without closing the thread" do
    other_user = FactoryBot.create(:user, :confirmed)
    root = discussed_record.comments.create!(user: author, body: "Root comment")
    first_reply = discussed_record.comments.create!(user: other_user, parent: root, body: "Existing reply")
    sign_in(author)
    visit discussion_path

    expect(page).not_to have_text("Existing reply")
    within("#reply_branch_comment_#{root.id}") { click_link "Load replies" }
    expect(page).to have_text("Existing reply")

    within("#content_comment_#{first_reply.id}") { click_link "Reply" }
    within("#reply_comment_#{first_reply.id}") do
      find(".CodeMirror").click
      page.send_keys("Nested reply")
      click_button "Post reply"
    end

    within("#reply_branch_comment_#{first_reply.id}") do
      expect(page).to have_text("Nested reply")
      expect(page).not_to have_link("Load replies")
    end
    child = Comment.find_by!(body: "Nested reply", parent: first_reply)

    within("#content_comment_#{first_reply.id}") { click_link "Reply" }
    within("#reply_comment_#{first_reply.id}") do
      find(".CodeMirror").click
      page.send_keys("Another reply in the open branch")
      click_button "Post reply"
    end
    within("#replies_comment_#{first_reply.id}") { expect(page).to have_text("Another reply in the open branch") }

    within("#content_comment_#{child.id}") { click_link "Edit" }
    within("#edit_comment_#{child.id}") do
      find(".CodeMirror-line", text: "Nested reply").click
      page.send_keys(:end, " (edited)")
      click_button "Save changes"
    end
    within("#content_comment_#{child.id}") do
      expect(page).to have_text("Nested reply (edited)")
      expect(page).to have_text("· edited")
    end

    within("#content_comment_#{root.id}") { click_button "Delete" }
    within("dialog[data-controller='deletion-dialog'][open]") do
      expect(page).to have_text("Are you sure you want to delete this?")
      click_button "No"
    end
    expect(page).to have_text("Root comment")
    expect(page).not_to have_text("Comment deleted")

    within("#content_comment_#{root.id}") { click_button "Delete" }
    within("dialog[data-controller='deletion-dialog'][open]") { click_button "Yes" }
    expect(page).to have_text("Comment deleted")
    expect(page).to have_text("Nested reply (edited)")

    within("#content_comment_#{child.id}") { click_button "Delete" }
    within("dialog[data-controller='deletion-dialog'][open]") { click_button "Yes" }
    expect(page).not_to have_css("#comment_#{child.id}")
    expect(page).to have_text("Existing reply")
    expect(page).to have_current_path(discussion_path)
  end

  scenario "Loads more comments and more replies into their own lists" do
    root = discussed_record.comments.create!(user: author, body: "Oldest comment")
    comments = Array.new(20) { discussed_record.comments.create!(user: author, body: "Another comment") }
    first = comments.last
    Array.new(20) { discussed_record.comments.create!(user: author, parent: first, body: "Earlier reply") }
    discussed_record.comments.create!(user: author, parent: first, body: "Last reply")
    visit discussion_path

    expect(page).not_to have_css("#comment_#{root.id}")
    within("#reply_branch_comment_#{first.id}") { click_link "Load replies" }
    expect(page).not_to have_text("Last reply")
    within("#load_more_replies_comment_#{first.id}") { click_link "Load more" }
    expect(page).to have_text("Last reply")
    expect(page).not_to have_css("#comment_#{root.id}")

    within("#load_more_comments_#{discussion_key}") { click_link "Load more" }
    expect(page).to have_text("Oldest comment")
    expect(page).to have_text("Last reply")
    expect(page).to have_current_path(discussion_path)
  end

  scenario "Opens an unloaded reply branch on posting and keeps the new reply after older pages" do
    root = discussed_record.comments.create!(user: author, body: "Root comment")
    20.times { discussed_record.comments.create!(user: author, parent: root, body: "Earlier reply") }
    discussed_record.comments.create!(user: author, parent: root, body: "Older reply on the next page")
    sign_in(author)
    visit discussion_path

    expect(page).not_to have_text("Earlier reply")
    within("#content_comment_#{root.id}") { click_link "Reply" }
    within("#reply_comment_#{root.id}") do
      find(".CodeMirror").click
      page.send_keys("My new reply")
      click_button "Post reply"
    end

    within("#reply_branch_comment_#{root.id}") do
      expect(page).to have_text("Earlier reply")
      expect(page).not_to have_text("Older reply on the next page")
      expect(page).to have_text("My new reply", count: 1)
      expect(page).not_to have_link("Load replies")
    end

    within("#content_comment_#{root.id}") { click_link "Reply" }
    within("#reply_comment_#{root.id}") do
      find(".CodeMirror").click
      page.send_keys("My second reply")
      click_button "Post reply"
    end

    within("#reply_branch_comment_#{root.id}") do
      expect(page).to have_text("My second reply", count: 1)
      click_link "Load more"
      expect(page).to have_text("Older reply on the next page")
      expect(page).to have_text("My new reply", count: 1)
      expect(page).not_to have_link("Load more")
      expect(all(".comment-body").map(&:text).last(3)).to eq(["Older reply on the next page", "My new reply", "My second reply"])
    end
    expect(page).to have_current_path(discussion_path)
  end

  scenario "Keeps deep reply branches within the record layout on mobile" do
    root = discussed_record.comments.create!(user: author, body: "Root comment")
    chain = [root]
    5.times do
      chain << discussed_record.comments.create!(user: author, parent: chain.last, body: "x" * 180)
    end
    sibling = discussed_record.comments.create!(user: author, parent: root, body: "Another direct reply")
    page.current_window.resize_to(390, 844)
    visit discussion_path

    chain[0...-1].each do |parent|
      within("#reply_branch_comment_#{parent.id}") { click_link "Load replies" }
    end

    expect(page).to have_css("#comment_#{chain.last.id}")
    expect(find("#comment_#{root.id}")).to match_style("border-bottom-width" => "0px")
    expect(find("#comment_#{sibling.id}")).to match_style("border-top-width" => "1px")
    expect(find("#reply_branch_comment_#{chain[2].id}")).to match_style("padding-inline-start" => /\A[1-9]/)
    expect(find("#reply_branch_comment_#{chain[3].id}")).to match_style("padding-inline-start" => "0px")
    section = find("section[aria-labelledby='comments']").native.rect
    body = find("#comment_#{chain.last.id} .comment-body").native.rect
    expect(body.x + body.width).to be <= section.x + section.width
  end

  scenario "Keeps an invalid Markdown draft after a Turbo response", :ignore_form_failures do
    sign_in(author)
    visit discussion_path

    find(".CodeMirror").click
    page.send_keys("   ")
    click_button "Post comment"

    expect(page).to have_css(".comment-markdown-editor small", text: "Body can't be blank")
    expect(page).to have_text("Body can't be blank", count: 1)
    expect(find("textarea[name='comment[body]']", visible: :all).value).to eq("   ")
    expect(Comment.where(record: discussed_record)).to be_empty
  end

  context "with comment reactions" do
    let(:reader) { FactoryBot.create(:user, :confirmed) }
    let(:comment) { discussed_record.comments.create!(user: author, body: "The last scene was excellent.") }

    scenario "Sets, switches, and clears a reaction with the compact picker" do
      comment.reactions.create!(user: author, kind: :like)
      sign_in(reader)
      visit discussion_path

      within("#content_comment_#{comment.id}") do
        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=like]", text: "1")
        find("button.comment-reaction-trigger[aria-label=React]").click
        expect(page).to have_css(".comment-reaction-picker:popover-open button", count: 8)
        find(".comment-reaction-choice:focus").send_keys(:escape)
        expect(page).not_to have_css(".comment-reaction-picker:popover-open")

        find("button.comment-reaction-trigger[aria-label=React]").click
        find(".comment-reaction-choice[data-reaction-kind=heart]").click

        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=heart][data-selected=true]", text: "1")
        expect(page).not_to have_css(".comment-reaction-picker:popover-open")
      end

      visit discussion_path

      within("#content_comment_#{comment.id}") do
        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=heart][data-selected=true]")
        find("button.comment-reaction-trigger[aria-label=React]").click
        expect(page).to have_css(".comment-reaction-choice[data-reaction-kind=heart][aria-pressed=true]")
        find(".comment-reaction-choice[data-reaction-kind=like]").click

        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=like][data-selected=true]", text: "2")
        expect(page).not_to have_css(".comment-reaction-count[data-reaction-kind=heart]")

        find("button.comment-reaction-trigger[aria-label=React]").click
        find(".comment-reaction-choice[data-reaction-kind=like][aria-pressed=true]").click
        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=like][data-selected=false]", text: "1")
      end

      expect(Reaction.where(reactable: comment).pluck(:user_id)).to eq([author.id])
    end

    scenario "Reacts to a reply loaded through Turbo" do
      reply = discussed_record.comments.create!(user: author, parent: comment, body: "The soundtrack was great too.")
      reply.reactions.create!(user: author, kind: :fire)
      sign_in(reader)
      visit discussion_path

      within("#reply_branch_comment_#{comment.id}") { click_link "Load replies" }
      within("#content_comment_#{reply.id}") do
        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=fire]", text: "1")
        find("button.comment-reaction-trigger[aria-label=React]").click
        find(".comment-reaction-choice[data-reaction-kind=fire]").click
        expect(page).to have_css(".comment-reaction-count[data-reaction-kind=fire][data-selected=true]", text: "2")
      end

      expect(Reaction.where(reactable: comment)).to be_empty
      expect(Reaction.find_by!(reactable: reply, user: reader).kind).to eq("fire")
    end
  end
end
