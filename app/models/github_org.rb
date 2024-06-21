class GithubOrg < ActiveRecord::Base
  has_many :github_users
end
