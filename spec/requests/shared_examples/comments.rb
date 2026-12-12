RSpec.shared_examples "a record discussion request" do |factory|
  let(:discussed_record) { FactoryBot.create(factory) }
  let(:discussion_key) { "#{discussed_record.model_name.param_key}_#{discussed_record.id}" }

  it "renders only the first page of top-level comments with a manual continuation" do
    author = FactoryBot.create(:user, :confirmed)
    comments = Array.new(21) { discussed_record.comments.create!(user: author, body: "A comment") }
    reply = discussed_record.comments.create!(user: author, parent: comments.last, body: "An unloaded reply")

    get discussion_path

    expect(response).to have_http_status(:ok)
    assert_select "turbo-frame[id=?] article", "comments_#{discussion_key}", count: 20
    assert_select "article#comment_#{comments.first.id}, article#comment_#{reply.id}", count: 0
    assert_select "turbo-frame[id=?] a[href=?][data-turbo-stream='true']", "load_more_comments_#{discussion_key}",
      comments_path(record_type: discussed_record.class.polymorphic_name, record_id: discussed_record.id, page: 2), text: "Load more"
  end
end
