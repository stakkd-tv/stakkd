require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Show comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :show do
    let(:discussion_path) { show_path(discussed_record) }
  end
end
