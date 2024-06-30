class GithubOrg < ApplicationRecord
  has_many :github_users, dependent: :destroy
end
