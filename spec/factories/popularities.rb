FactoryBot.define do
  factory :popularity do
    association :item, factory: :movie
  end
end
