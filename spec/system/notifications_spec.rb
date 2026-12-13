require "rails_helper"

RSpec.feature "Notifications", type: :system, js: true do
  scenario "Unread rows stay highlighted until refresh and the avatar indicator clears after the last page" do
    stub_const("NotificationsController::PER_PAGE", 1)
    recipient = FactoryBot.create(:user, :confirmed)
    actor = FactoryBot.create(:user, :confirmed)
    record = FactoryBot.create(:franchise)
    comment = record.comments.create!(user: actor, body: "A reply")
    older = recipient.notifications.create!(actor:, source: comment, kind: "mention", created_at: 1.day.ago)
    newer = recipient.notifications.create!(actor:, source: comment, kind: "reply")
    sign_in(recipient)

    visit notifications_path

    expect(page).to have_css("#notification_#{newer.id}[data-unread]")
    expect(page).to have_css('[data-nav-target="user"] > div [data-notifications-unread]', visible: :visible)
    expect(newer.reload.read_at).to be_present
    expect(older.reload.read_at).to be_nil

    click_link "Show older notifications"

    expect(page).to have_css("#notification_#{older.id}[data-unread]")
    expect(page).to have_no_css("[data-notifications-unread]", visible: :all)
    expect(older.reload.read_at).to be_present

    refresh

    expect(page).to have_css("#notification_#{older.id}:not([data-unread])")
  end
end
