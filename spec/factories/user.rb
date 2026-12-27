FactoryBot.define do
  factory :user do
    sequence(:email_address) { |n| "test#{n}@example.com" }
    password { "top-secret" }
    sequence(:username) { |n| "user#{n}" }

    trait :confirmed do
      confirmed_at { Time.current }
    end

    trait :all_access do
      admin_access { association(:admin_access, :all_access, user: instance) }
    end
  end
end
