class GithubUser < ActiveRecord::Base
  belongs_to :github_org
end
