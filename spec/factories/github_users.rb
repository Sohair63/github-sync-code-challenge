FactoryBot.define do
  factory :github_user do
    association :github_org

    name { "foobar" }
  end
end
