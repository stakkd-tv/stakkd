require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Person comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :person do
    let(:discussion_path) { person_path(discussed_record) }
  end
end
